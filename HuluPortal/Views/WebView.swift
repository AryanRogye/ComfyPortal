//
//  WebView.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI
import WebKit

/// Bridges a `WKWebView` from `WebViewModel` into SwiftUI.
struct WebView: UIViewRepresentable {

    let viewModel: WebViewModel

    func makeUIView(context: Context) -> WKWebView {
        let wv = viewModel.webView
        wv.navigationDelegate = context.coordinator
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        // Nothing to update — the view model drives all mutations.
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(viewModel: viewModel)
    }

    // MARK: – Navigation Delegate

    final class Coordinator: NSObject, WKNavigationDelegate {

        let viewModel: WebViewModel

        init(viewModel: WebViewModel) {
            self.viewModel = viewModel
        }

        /// Only intercept user-tapped links that leave hulu.com.
        /// All redirects, form submissions, and sub-resource loads are allowed
        /// through so Hulu's internal CDN/auth/tracking flows aren't broken.
        /// In freeroam mode, everything is allowed — acts like a regular browser.
        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            // Freeroam mode: allow everything, no restrictions
            if UserDefaults.standard.bool(forKey: "freeroamMode") {
                decisionHandler(.allow)
                return
            }

            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }

            // Only gate user-tapped links — let everything else through
            guard navigationAction.navigationType == .linkActivated else {
                decisionHandler(.allow)
                return
            }

            let host = url.host?.lowercased() ?? ""

            // Allow links that stay on hulu.com
            if host.isEmpty || host == "hulu.com" || host.hasSuffix(".hulu.com") {
                decisionHandler(.allow)
                return
            }

            // User tapped a link that leaves hulu.com → open in Safari
            Task { @MainActor in
                UIApplication.shared.open(url)
            }
            decisionHandler(.cancel)
        }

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

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            Task { @MainActor in
                viewModel.showError = false
                viewModel.refreshFaviconURL()
            }
        }
    }
}
