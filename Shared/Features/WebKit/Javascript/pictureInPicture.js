//
//  pictureInPicture.js
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/20/26.
//

(function () {
    if (window.__comfyPiP) return;

    function videos() {
        return Array.from(document.querySelectorAll("video"));
    }

    function activeVideo() {
        return document.pictureInPictureElement || videos().find(
            video => video.webkitPresentationMode === "picture-in-picture"
        ) || null;
    }

    function getVideo() {
        // Sites can retain unloaded players and thumbnail videos alongside playback.
        const candidates = videos().filter(video => video.readyState >= 1 && video.videoWidth > 0);
        return candidates.find(video => !video.paused && !video.ended) || candidates[0] || null;
    }

    function result(success, reason, api = null) {
        return { success, active: !!activeVideo(), reason, api };
    }

    function setWebKitMode(video, mode) {
        // The WebKit setter returns void; wait for the actual presentation change.
        return new Promise((resolve, reject) => {
            let timeout;
            function finish(error) {
                clearTimeout(timeout);
                video.removeEventListener("webkitpresentationmodechanged", changed);
                if (error) reject(error);
                else resolve();
            }
            function changed() {
                if (video.webkitPresentationMode === mode) finish();
            }
            video.addEventListener("webkitpresentationmodechanged", changed);
            timeout = setTimeout(() => finish(new Error("Presentation mode did not change to " + mode)), 1500);
            try {
                video.webkitSetPresentationMode(mode);
                changed();
            } catch (error) {
                finish(error);
            }
        });
    }

    async function enter() {
        if (activeVideo()) return result(true, "already-active");
        const video = getVideo();
        if (!video) return result(false, "no-ready-video");

        let api = null;
        try {
            // WKWebView supports Safari's presentation API independently of the standard API.
            if (typeof video.webkitSetPresentationMode === "function" &&
                typeof video.webkitSupportsPresentationMode === "function" &&
                video.webkitSupportsPresentationMode("picture-in-picture")) {
                api = "webkit";
                await setWebKitMode(video, "picture-in-picture");
            } else if (typeof video.requestPictureInPicture === "function") {
                api = "standard";
                await video.requestPictureInPicture();
            } else {
                return result(false, "unsupported-api");
            }
            return result(!!activeVideo(), activeVideo() ? "entered" : "entry-not-confirmed", api);
        } catch (error) {
            return result(false, String(error.name || "Error") + ": " + error.message, api);
        }
    }

    async function exit() {
        const video = activeVideo();
        if (!video) return result(true, "already-inactive");

        let api = null;
        try {
            if (video.webkitPresentationMode === "picture-in-picture" &&
                typeof video.webkitSetPresentationMode === "function") {
                api = "webkit";
                await setWebKitMode(video, "inline");
            } else if (typeof document.exitPictureInPicture === "function") {
                api = "standard";
                await document.exitPictureInPicture();
            } else {
                return result(false, "unsupported-exit-api");
            }
            return result(!activeVideo(), activeVideo() ? "exit-not-confirmed" : "exited", api);
        } catch (error) {
            return result(false, String(error.name || "Error") + ": " + error.message, api);
        }
    }

    window.__comfyPiP = {
        enter,
        exit,
        toggle() { return activeVideo() ? exit() : enter(); },
        isActive() { return !!activeVideo(); }
    };
})();
