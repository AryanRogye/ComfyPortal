//
//  WebView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI
import WebKit

/// Bridges a `WKWebView` from `WebViewModel` into SwiftUI.
struct WebView: UIViewRepresentable {

    let viewModel: WebViewModel
    let showAdvancedVideo: Bool

    func makeUIView(context: Context) -> WKWebView {
        let wv = viewModel.webView
        context.coordinator.attach(to: wv)
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.showAdvancedVideo = showAdvancedVideo

        /// if user chooses to show advanced video
        if showAdvancedVideo {
            /// if is playing a video then show the style
            context.coordinator.showVideoPlayerStyle()
        }
        /// if user turned off show advanced video
        else {
            context.coordinator.resetVideoPlayerStyle()
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            viewModel: viewModel,
            showAdvancedVideo: showAdvancedVideo
        )
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        // Split changes can mount a new wrapper around the same WKWebView
        // before SwiftUI dismantles the old one. Only its current owner may
        // remove delegates, message handlers, or the active video styling.
        guard uiView.navigationDelegate === coordinator else { return }
        coordinator.resetVideoPlayerStyle()
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "didVideoPlay")
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "didVideoStop")
        uiView.navigationDelegate = nil
        uiView.uiDelegate = nil
    }

    // MARK: – Web View Delegates

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {

        let viewModel: WebViewModel
        var isPlayingVideo: Bool = false
        var showAdvancedVideo: Bool
        private var videoFrame: WKFrameInfo?

        private static let didVideoPlayJavascript = """
        (() => {
        if (window.__comfyPortalVideoListeners) return;
        window.__comfyPortalVideoListeners = true;
        document.addEventListener("play", (event) => {
            if (event.target.tagName === "VIDEO") {
                window.__comfyPortalPlayingVideo = event.target;
                window.webkit.messageHandlers.didVideoPlay.postMessage({});
            }
        }, true);

        document.addEventListener("pause", (event) => {
            if (event.target.tagName === "VIDEO" && window.__comfyPortalPlayingVideo === event.target) {
                window.webkit.messageHandlers.didVideoStop.postMessage({});
            }
        }, true);
        })();
        """

        init(viewModel: WebViewModel, showAdvancedVideo: Bool) {
            self.viewModel = viewModel
            self.showAdvancedVideo = showAdvancedVideo
            super.init()
        }

        func attach(to webView: WKWebView) {
            webView.navigationDelegate = self
            webView.uiDelegate = self
            let didVideoPlayScript = WKUserScript(
                source: Self.didVideoPlayJavascript,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: false
            )
            if !webView.configuration.userContentController.userScripts.contains(where: {
                $0.source == Self.didVideoPlayJavascript
            }) {
                webView.configuration.userContentController.addUserScript(didVideoPlayScript)
            }
            webView.configuration.userContentController.removeScriptMessageHandler(forName: "didVideoPlay")
            webView.configuration.userContentController.removeScriptMessageHandler(forName: "didVideoStop")
            webView.configuration.userContentController.add(self, name: "didVideoPlay")
            webView.configuration.userContentController.add(self, name: "didVideoStop")
            webView.evaluateJavaScript(Self.didVideoPlayJavascript)
        }

        public func showVideoPlayerStyle() {
            viewModel.webView.evaluateJavaScript("""
            (() => {
            const tracked = window.__comfyPortalPlayingVideo;
                const video = tracked?.isConnected && !tracked.paused ? tracked :
                    Array.from(document.querySelectorAll("video")).find(v => !v.paused && !v.ended);
            const previous = window.__comfyPortalExpandedPlayer;
                if (previous?.video === video) return;
                previous?.restore();
                if (!video) return;

                // Keep YouTube's controls and captions in the same player.
                const player = video.closest(".html5-video-player") || video;
                // YouTube can rewrite inline geometry in response to our resize.
                // Save layout properties without rolling back playback/UI styles.
                const layoutProperties = [
                    "position", "top", "right", "bottom", "left", "inset",
                    "width", "height", "min-width", "min-height", "max-width", "max-height",
                    "transform", "translate", "scale", "margin", "padding", "z-index"
                ];
                const isLayoutProperty = name => layoutProperties.includes(name) ||
                    /^(margin|padding|inset)-/.test(name);
                const layoutElements = new Set([player, video,
                    ...player.querySelectorAll(".html5-video-container, .ytp-chrome-bottom")]);
                for (let node = player.parentElement; node; node = node.parentElement) {
                    layoutElements.add(node);
                }
                const originalLayout = Array.from(layoutElements, element => ({
                    element,
                    values: Array.from(element.style).filter(isLayoutProperty).map(name => [name,
                        element.style.getPropertyValue(name),
                        element.style.getPropertyPriority(name)])
                }));
                const marked = [];
                function mark(element, name) {
                    marked.push([element, name, element.getAttribute(name)]);
                    element.setAttribute(name, "");
                }
                mark(player, "data-hp-player");
                mark(video, "data-hp-video");
                for (let node = player.parentElement; node; node = node.parentElement) {
                    mark(node, "data-hp-ancestor");
                }
                const style = document.createElement("style");
                style.textContent = `
                    [data-hp-ancestor] {
                        transform: none !important; filter: none !important;
                        perspective: none !important; contain: none !important;
                        will-change: auto !important; overflow: visible !important;
                        clip: auto !important; clip-path: none !important;
                        opacity: 1 !important; isolation: auto !important;
                        z-index: auto !important;
                    }
                    html[data-hp-ancestor], body[data-hp-ancestor] {
                        overflow: hidden !important;
                    }
                    [data-hp-ancestor] > :not([data-hp-ancestor]):not([data-hp-player]) {
                        visibility: hidden !important;
                    }
                    [data-hp-player] {
                        position: fixed !important; inset: 0 !important;
                        width: 100% !important; height: 100% !important;
                        max-width: none !important; max-height: none !important;
                        min-width: 0 !important; min-height: 0 !important;
                        margin: 0 !important; padding: 0 !important;
                        transform: none !important; z-index: 2147483647 !important;
                        background: black !important; visibility: visible !important;
                    }
                    [data-hp-player] .html5-video-container {
                        position: absolute !important; inset: 0 !important;
                        width: 100% !important; height: 100% !important;
                    }
                    [data-hp-video] {
                        position: absolute !important; inset: 0 !important;
                        width: 100% !important; height: 100% !important;
                        max-width: none !important; max-height: none !important;
                        margin: 0 !important; transform: none !important;
                        object-fit: contain !important;
                    }
                    video[data-hp-player] { position: fixed !important; }
                `;
                (document.head || document.documentElement).appendChild(style);
                window.__comfyPortalExpandedPlayer = {
                    video,
                    restore() {
                        style.remove();
                        for (const [element, name, original] of marked) {
                            if (original === null) element.removeAttribute(name);
                            else element.setAttribute(name, original);
                        }
                        delete window.__comfyPortalExpandedPlayer;
                        for (const { element, values } of originalLayout) {
                            for (const name of Array.from(element.style).filter(isLayoutProperty)) {
                                element.style.removeProperty(name);
                            }
                            for (const [name, value, priority] of values) {
                                if (value) element.style.setProperty(name, value, priority);
                            }
                        }
                        // Let the normal document layout settle before the site
                        // measures its player again. Do not resize a newer expansion.
                        requestAnimationFrame(() => {
                            if (window.__comfyPortalExpandedPlayer) return;
                            window.dispatchEvent(new Event("resize"));
                            window.dispatchEvent(new Event("scroll"));
                        });
                    }
                };
                window.dispatchEvent(new Event("resize"));
            })();
            """, in: videoFrame, in: .page, completionHandler: nil)
        }
        public func resetVideoPlayerStyle() {
            viewModel.webView.evaluateJavaScript("""
            window.__comfyPortalExpandedPlayer?.restore();
            """, in: videoFrame, in: .page, completionHandler: nil)
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            switch message.name {
            case "didVideoPlay":
                videoFrame = message.frameInfo
                isPlayingVideo = true
                if showAdvancedVideo {
                    showVideoPlayerStyle()
                }
            case "didVideoStop":
                isPlayingVideo = false
                if showAdvancedVideo {
                    resetVideoPlayerStyle()
                }

            default:
                break;
            }
        }

        /// Turns user-tapped universal links into programmatic web view loads.
        /// This keeps associated links, such as x.com, from opening their app.
        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            // Authentication flows commonly use form submissions and server
            // redirects, so update filtering for every main-frame navigation,
            // not only links that ComfyPortal loads manually.
            if navigationAction.targetFrame?.isMainFrame == true {
                viewModel.updateNetworkFiltering(for: navigationAction.request.url)
            }

            // A missing target is a new-window request. Only promote actual
            // links from the page; window.open() and embedded ad pop-ups must
            // never replace the current tab, even when triggered by a tap.
            if navigationAction.targetFrame == nil {
                decisionHandler(.cancel)
                if Self.canOpenInCurrentTab(navigationAction) {
                    viewModel.updateNetworkFiltering(for: navigationAction.request.url)
                    webView.load(navigationAction.request)
                }
                return
            }

            guard navigationAction.navigationType == .linkActivated,
                  navigationAction.targetFrame?.isMainFrame == true,
                  Self.isWebRequest(navigationAction.request) else {
                decisionHandler(.allow)
                return
            }

            decisionHandler(.cancel)
            webView.load(navigationAction.request)
        }

        /// Apply the same restriction if WebKit delivers a new-window request
        /// directly to the UI delegate. Never load arbitrary scripted pop-ups.
        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            guard navigationAction.targetFrame == nil,
                  Self.canOpenInCurrentTab(navigationAction) else { return nil }
            webView.load(navigationAction.request)
            return nil
        }

        private static func canOpenInCurrentTab(_ action: WKNavigationAction) -> Bool {
            action.navigationType == .linkActivated
                && action.sourceFrame.isMainFrame
                && isWebRequest(action.request)
        }

        private static func isWebRequest(_ request: URLRequest) -> Bool {
            guard let scheme = request.url?.scheme?.lowercased() else { return false }
            return scheme == "http" || scheme == "https"
        }

        /// Errors
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            Task { @MainActor in
                viewModel.handleLoadFailure(error)
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            Task { @MainActor in
                viewModel.handleLoadFailure(error)
            }
        }

        /// Navigation Did Finish
        /// - Tag: WKNavigationDelegate_didFinishNavigation
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            Task { @MainActor in
                viewModel.showError = false
                viewModel.refreshFaviconURL()

                guard let url = webView.url else { return }
                let title = webView.title ?? url.host() ?? url.absoluteString

                viewModel.recordHistory(url: url, title: title)
            }
        }
    }
}
