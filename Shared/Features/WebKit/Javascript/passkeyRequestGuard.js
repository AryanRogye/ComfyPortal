//
//  passkeyRequestGuard.js
//  ComfyPortal
//
//  Keeps passkey requests from getting stuck in macOS.
//
//  macOS allows one passkey request per app. If one never finishes, it refuses
//  every later one with error 1004 until AuthenticationServicesAgent restarts.
//  Autofill requests start on page load and wait in the background, so they are
//  kept in the page and never sent to macOS. Chromium avoids sending them too.
//
//  Must run in the page's own content world, at document start, in every frame.
//

(() => {
    const prototype = window.CredentialsContainer?.prototype;
    if (!prototype) return;

    // The passkey request running in this frame, if any.
    let active = null;

    // Tells the app what happened so it can log it. Sends no passkey data.
    function report(event, detail = "") {
        try {
            window.webkit?.messageHandlers?.passkeyRequestGuard?.postMessage({ event, detail });
        } catch {
            // Logging must never break sign-in.
        }
    }

    // Tell sites that passkey autofill is not available.
    const publicKeyCredential = window.PublicKeyCredential;
    if (publicKeyCredential?.isConditionalMediationAvailable) {
        publicKeyCredential.isConditionalMediationAvailable = async () => false;
    }
    if (publicKeyCredential?.getClientCapabilities) {
        const getClientCapabilities = publicKeyCredential.getClientCapabilities;
        publicKeyCredential.getClientCapabilities = async () => ({
            ...await getClientCapabilities.call(publicKeyCredential),
            conditionalGet: false
        });
    }

    // Some sites ask for autofill without checking. Wait like a real autofill
    // request that nobody picks from, and end only when the site cancels it.
    function holdAutofill(signal) {
        report("heldAutofill");
        return new Promise((_, reject) => {
            if (signal?.aborted) return reject(signal.reason);
            signal?.addEventListener("abort", () => reject(signal.reason), { once: true });
        });
    }

    function guard(original) {
        return async function (options) {
            // Leave non-passkey credential requests alone.
            if (!options?.publicKey) return original.call(this, options);

            // Only one request can run at a time.
            if (active) {
                report("blocked");
                throw new DOMException("A passkey request is already running.", "NotAllowedError");
            }

            // Use our own signal so we can cancel, but still follow the site's.
            const controller = new AbortController();
            const siteSignal = options.signal;
            const forwardAbort = () => controller.abort(siteSignal.reason);
            if (siteSignal?.aborted) forwardAbort();
            siteSignal?.addEventListener("abort", forwardAbort, { once: true });

            active = controller;
            report("started");
            try {
                const credential = await original.call(this, { ...options, signal: controller.signal });
                report("succeeded");
                return credential;
            } catch (error) {
                report("failed", `${error?.name}: ${error?.message}`);
                throw error;
            } finally {
                siteSignal?.removeEventListener("abort", forwardAbort);
                active = null;
            }
        };
    }

    const guardedGet = guard(prototype.get);
    prototype.get = function (options) {
        if (options?.publicKey && options.mediation === "conditional") {
            return holdAutofill(options.signal);
        }
        return guardedGet.call(this, options);
    };
    prototype.create = guard(prototype.create);

    // Do not leave a request running after the page goes away.
    window.addEventListener("pagehide", () => active?.abort());

    report("installed");
})();
