
(() => {
    "use strict";

    if (window.__comfyPasswordManagerInstalled) return;

    const handler = window.webkit?.messageHandlers?.comfyPasswordManager;
    if (!handler) return;

    window.__comfyPasswordManagerInstalled = true;

    let activeField = null;
    let blurTimeout = null;
    let overlayKeyboardActive = false;
    let lastSubmissionTime = 0;

    const send = (payload) => {
        try {
            handler.postMessage(payload);
        } catch (error) {
            console.error("[ComfyPasswordManager] Message failed", error);
        }
    };

    function ensureFieldID(element) {
        if (!element) return null;

        if (!element.dataset.comfyPasswordFieldId) {
            const id = crypto.randomUUID();
            element.dataset.comfyPasswordFieldId = `comfy-${id}`;
        }

        return element.dataset.comfyPasswordFieldId;
    }

    function isVisible(element) {
        if (!element) return false;

        const rect = element.getBoundingClientRect();
        const style = getComputedStyle(element);

        return (
                rect.width > 0 &&
                rect.height > 0 &&
                style.display !== "none" &&
                style.visibility !== "hidden"
                );
    }

    function isRelevantInput(element) {
        return (
                element instanceof HTMLInputElement &&
                !element.disabled &&
                !element.readOnly &&
                ["text", "email", "password", "tel"].includes(element.type)
                );
    }

    function isUsernameField(element) {
        if (!isRelevantInput(element) || element.type === "password") {
            return false;
        }

        const attributes = [
            element.name,
            element.id,
            element.placeholder,
            element.autocomplete,
            element.getAttribute("aria-label")
        ].filter(Boolean).join(" ").toLowerCase();

        return (
                element.type === "email" ||
                ["email", "user", "login", "identifier"].some(
                                                              keyword => attributes.includes(keyword)
                                                              )
                );
    }

    function fieldKind(element) {
        if (!isRelevantInput(element)) return null;

        if (element.type === "password") return "password";
        if (element.type === "email") return "email";
        if (isUsernameField(element)) return "username";

        return null;
    }

    // Some sites ask for the email first and the password on the next screen.
    // Example: auth.hulu.com/web/login/enter-email
    // Only true when the field or the page address says it is for signing in,
    // so newsletter boxes don't get password suggestions.
    function isUsernameStep(usernameField) {
        if (!usernameField) return false;

        const details = [
            usernameField.name,
            usernameField.id,
            usernameField.placeholder,
            usernameField.form?.id,
            usernameField.form?.getAttribute("action")
        ].filter(Boolean).join(" ");

        if (/newsletter|subscribe/i.test(details)) return false;
        if (/\b(username|webauthn)\b/i.test(usernameField.autocomplete || "")) return true;

        return /(^|[^a-z])(log[-_]?in|sign[-_]?in|log[-_]?on|auth|sso)([^a-z]|$)/i.test(
            location.hostname + location.pathname
        );
    }

    function relevantFields(element) {
        const scope =
        element.form ||
        element.closest("form") ||
        document;

        const inputs = [...scope.querySelectorAll("input")]
        .filter(isRelevantInput)
        .filter(isVisible);

        const passwordFields = inputs.filter(
                                             input => input.type === "password"
                                             );

        const usernameField = inputs.find(isUsernameField) || null;

        if (!passwordFields.length && !isUsernameStep(usernameField)) return null;

        const createAccount = passwordFields.some(
                                                  input => input.autocomplete === "new-password"
                                                  ) || passwordFields.length > 1;

        return {
            action: createAccount ? "createAccount" : "login",
            usernameField,
            passwordFields
        };
    }

    function fieldRect(element) {
        const rect = element.getBoundingClientRect();

        return {
            x: rect.x,
            y: rect.y,
            width: rect.width,
            height: rect.height
        };
    }

    function focusPayload(element) {
        const group = relevantFields(element);
        const kind = fieldKind(element);

        if (!group || !kind) return null;

        return {
            fieldID: ensureFieldID(element),
            hostname: location.hostname,
            action: group.action,
            fieldKind: kind,
            usernameFieldID: ensureFieldID(group.usernameField),
            passwordFieldIDs: group.passwordFields.map(ensureFieldID),
            rect: fieldRect(element)
        };
    }

    function handleFocus(event) {
        const element = event.target;

        if (!(element instanceof HTMLInputElement)) return;

        const payload = focusPayload(element);

        if (!payload) {
            activeField = null;
            return;
        }

        clearTimeout(blurTimeout);
        activeField = element;

        send({
            type: "focus",
            focus: payload
        });
    }

    function handleBlur(event) {
        const element = event.target;

        if (element !== activeField) return;

        clearTimeout(blurTimeout);

        blurTimeout = setTimeout(() => {
            if (document.activeElement === element) return;

            activeField = null;

            send({
                type: "blur",
                fieldID: ensureFieldID(element)
            });
        }, 50);
    }

    function updateFieldRect() {
        if (!activeField || !isVisible(activeField)) return;

        send({
            type: "rect",
            fieldID: ensureFieldID(activeField),
            rect: fieldRect(activeField)
        });
    }

    function handleKeyDown(event) {
        if (!overlayKeyboardActive || event.target !== activeField) {
            return;
        }

        const commands = {
            ArrowDown: "moveDown",
            ArrowUp: "moveUp",
            Enter: "activate",
            Escape: "dismiss"
        };

        const command = commands[event.key];
        if (!command) return;

        event.preventDefault();
        event.stopPropagation();

        send({
            type: "keyCommand",
            keyCommand: command
        });
    }

    function fieldByID(id) {
        if (!id) return null;

        return [...document.querySelectorAll(
                                             "[data-comfy-password-field-id]"
                                             )].find(
                                                     element => element.dataset.comfyPasswordFieldId === id
                                                     ) || null;
    }

    function fillField(element, value) {
        if (!element || typeof value !== "string") return;

        element.focus();

        const descriptor = Object.getOwnPropertyDescriptor(
                                                           HTMLInputElement.prototype,
                                                           "value"
                                                           );

        if (descriptor?.set) {
            descriptor.set.call(element, value);
        } else {
            element.value = value;
        }

        element.dispatchEvent(new InputEvent("input", {
            bubbles: true,
            composed: true,
            inputType: "insertReplacementText",
            data: element.type === "password" ? null : value
        }));

        element.dispatchEvent(new Event("change", {
            bubbles: true
        }));
    }

    // MARK: - Credential Submission

    function captureSubmission(element) {
        const group = relevantFields(element);
        if (!group) return;

        // Email-only screen: remember the email for the password screen that comes next.
        if (!group.passwordFields.length) {
            const username = group.usernameField.value.trim();
            if (username) send({ type: "username", username });
            return;
        }

        const passwordField = group.passwordFields.find(
                                                        input => input.value.length > 0
                                                        );

        if (!passwordField) return;

        const now = Date.now();

        // Suppress duplicate click + submit notifications.
        // No additional password copy is retained for deduplication.
        if (now - lastSubmissionTime < 1500) return;

        lastSubmissionTime = now;

        send({
            type: "submit",
            submission: {
                hostname: location.hostname,
                origin: location.origin,
                action: group.action,
                username: group.usernameField?.value || null,
                password: passwordField.value
            }
        });
    }

    function handleSubmit(event) {
        if (!(event.target instanceof HTMLFormElement)) return;

        captureSubmission(event.target);
    }

    function handleSubmitClick(event) {
        if (!(event.target instanceof Element)) return;

        const button = event.target.closest(
                                            'button, input[type="submit"], input[type="button"]'
                                            );

        if (!button) return;

        const label = [
            button.textContent,
            button.value,
            button.getAttribute("aria-label")
        ].filter(Boolean).join(" ").toLowerCase();

        const isLoginButton = [
            "sign in",
            "signin",
            "log in",
            "login",
            "continue",
            "next",
            "submit",
            "register",
            "sign up"
        ].some(keyword => label.includes(keyword));

        if (!isLoginButton) return;

        captureSubmission(button);
    }

    // MARK: - Native API

    window.__comfyPasswordManager = {
        fillCredentials(request) {
            if (!request || typeof request !== "object") return;

            if (request.usernameFieldID) {
                fillField(
                          fieldByID(request.usernameFieldID),
                          request.username
                          );
            }

            for (const id of request.passwordFieldIDs || []) {
                fillField(fieldByID(id), request.password);
            }
        },

        setOverlayKeyboardActive(active) {
            overlayKeyboardActive = Boolean(active);
        }
    };

    // MARK: - Event Listeners

    document.addEventListener("focusin", handleFocus, true);
    document.addEventListener("focusout", handleBlur, true);
    document.addEventListener("keydown", handleKeyDown, true);

    document.addEventListener("submit", handleSubmit, true);
    document.addEventListener("click", handleSubmitClick, true);

    window.addEventListener("scroll", updateFieldRect, true);
    window.addEventListener("resize", updateFieldRect, true);
})();
