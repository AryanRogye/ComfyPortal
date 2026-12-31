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

    // Remember the source too, since feeds reuse video elements for new clips.
    let lastInteraction;
    document.addEventListener("pointerdown", event => {
        const video = event.target;
        if (event.isTrusted && video instanceof HTMLVideoElement) {
            lastInteraction = { video: new WeakRef(video), source: video.currentSrc };
        }
    }, true);

    function getVideo(automatic) {
        let best = null;
        let largestArea = 0;
        for (const video of videos()) {
            if (video.paused || video.ended || video.readyState < 1 ||
                !video.videoWidth || video.disablePictureInPicture) continue;
            if (!video.checkVisibility({ opacityProperty: true, visibilityProperty: true })) continue;

            // Only count the part of the player visible in the viewport.
            const rect = video.getBoundingClientRect();
            const width = Math.min(rect.right, window.innerWidth) - Math.max(rect.left, 0);
            const height = Math.min(rect.bottom, window.innerHeight) - Math.max(rect.top, 0);
            if (width <= 0 || height <= 0) continue;
            if (lastInteraction?.video.deref() === video && lastInteraction.source === video.currentSrc) {
                return video;
            }

            // Avoid silently autoplaying previews when switching tabs.
            if (automatic && (video.muted || video.volume === 0 || video.audioTracks?.length === 0 ||
                width < 160 || height < 90)) continue;
            if (width * height > largestArea) {
                largestArea = width * height;
                best = video;
            }
        }
        return best;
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

    async function enter(automatic = true) {
        if (activeVideo()) return result(true, "already-active");
        const video = getVideo(automatic);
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
        toggle() { return activeVideo() ? exit() : enter(false); },
        isActive() { return !!activeVideo(); }
    };
})();
