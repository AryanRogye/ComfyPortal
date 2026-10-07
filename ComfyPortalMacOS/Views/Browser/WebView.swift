//
//  WebView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI
import WebKit

/// Bridges a `WKWebView` from `WebViewModel` into SwiftUI.
struct WebView: NSViewRepresentable {

    let viewModel: WebViewModel

    func makeNSView(context: Context) -> WKWebView {
        let wv = viewModel.webView
        context.coordinator.attach(to: wv)
        return wv
    }

    func updateNSView(_ uiView: WKWebView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(
            viewModel: viewModel
        )
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: Coordinator) {
        // Split changes can mount a new wrapper around the same WKWebView
        // before SwiftUI dismantles the old one. Only its current owner may
        // remove delegates, message handlers, or the active video styling.
        guard nsView.navigationDelegate === coordinator else { return }
        nsView.configuration.userContentController.removeScriptMessageHandler(forName: "didVideoPlay")
        nsView.configuration.userContentController.removeScriptMessageHandler(forName: "didVideoStop")
        nsView.navigationDelegate = nil
        nsView.uiDelegate = nil
    }

    // MARK: – Web View Delegates

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {

        let viewModel: WebViewModel
        var isPlayingVideo: Bool = false
        private var videoFrame: WKFrameInfo?

        init(viewModel: WebViewModel) {
            self.viewModel = viewModel
            super.init()
        }

        func attach(to webView: WKWebView) {
            webView.navigationDelegate = self
            webView.uiDelegate = self
        }

        /// Turns user-tapped universal links into programmatic web view loads.
        /// This keeps associated links, such as x.com, from opening their app.
        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            // A missing target is a new-window request. Only promote actual
            // links from the page; window.open() and embedded ad pop-ups must
            // never replace the current tab, even when triggered by a tap.
            if navigationAction.targetFrame == nil {
                decisionHandler(.cancel)
                if Self.canOpenInCurrentTab(navigationAction) {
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

            let nsError = error as NSError

            print("🚨 PROVISIONAL NAVIGATION FAILED")
            print("URL:", webView.url?.absoluteString ?? "nil")
            print("domain:", nsError.domain)
            print("code:", nsError.code)
            print("description:", error.localizedDescription)
            print("description:", nsError.localizedDescription)
            print("userInfo:", nsError.userInfo)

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
                viewModel.attachOutlookScripts()
                viewModel.loadPageColor()
                viewModel.loadPID()

                guard let url = webView.url else { return }
                let title = webView.title ?? url.host() ?? url.absoluteString

                viewModel.recordHistory(url: url, title: title)
            }
        }
    }
}
