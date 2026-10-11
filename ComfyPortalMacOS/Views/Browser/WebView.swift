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

    @Bindable var tabManager: TabManager
    @Bindable var passwordManager: PasswordManager
    let viewModel: WebViewModel

    func makeNSView(context: Context) -> WKWebView {
        let wv = viewModel.webView
        context.coordinator.attach(to: wv)
        return wv
    }

    func updateNSView(_ uiView: WKWebView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onOpenLinkInNewTab: { url in
                tabManager.addTab(switchTo: true, loadingUrl: url)
            },
            passwordManager: passwordManager,
            viewModel: viewModel
        )
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: Coordinator) {
        // Tab changes can mount a new wrapper around the same WKWebView
        // before SwiftUI dismantles the old one. Only its current owner may
        // remove delegates, message handlers, or the active video styling.
        guard nsView.navigationDelegate === coordinator else { return }

        // The tab's model owns the page beyond this wrapper's lifetime.
        // Detaching it must preserve navigation, title, and page state.
        nsView.navigationDelegate = nil
        nsView.uiDelegate = nil

        let world = WKContentWorld.world(name: "ComfyPortalPasswordManager")

        nsView.configuration.userContentController.removeScriptMessageHandler(forName: "comfyPasswordManager", contentWorld: world)
    }

    // MARK: – Web View Delegates

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {

        let viewModel: WebViewModel
        var isPlayingVideo: Bool = false
        let onOpenLinkInNewTab: (URL) -> Void
        let passwordManager: PasswordManager
        private var videoFrame: WKFrameInfo?

        init(
            onOpenLinkInNewTab: @escaping (URL) -> Void,
            passwordManager: PasswordManager,
            viewModel: WebViewModel
        ) {
            self.onOpenLinkInNewTab = onOpenLinkInNewTab
            self.passwordManager = passwordManager
            self.viewModel = viewModel
            super.init()
        }

        func attach(to webView: WKWebView) {
            webView.navigationDelegate = self
            webView.uiDelegate = self
            attachUserScripts(to: webView)
        }

        /// Turns user-tapped universal links into programmatic web view loads.
        /// This keeps associated links, such as x.com, from opening their app.
        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            if Self.isGoogleSignIn(navigationAction.request) {
                decisionHandler(.cancel)
                viewModel.blockedGoogleSignIn = true
                viewModel.errorMessage = "Google sign-in is unavailable in this browser. Choose another sign-in method on the site."
                viewModel.showError = true
                return
            }

            // Let eligible new-window requests reach the UI delegate. WebKit
            // checks user interaction for window.open() because this web view
            // has javaScriptCanOpenWindowsAutomatically disabled.
            if navigationAction.targetFrame == nil {
                decisionHandler(Self.canOpenInCurrentTab(navigationAction) ? .allow : .cancel)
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

        /// Handle both ordinary target=_blank links and user-initiated
        /// window.open() calls, which WebKit reports as .other.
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
            (action.navigationType == .linkActivated || action.navigationType == .other)
                && action.sourceFrame.isMainFrame
                && isWebRequest(action.request)
        }

        private static func isWebRequest(_ request: URLRequest) -> Bool {
            guard let scheme = request.url?.scheme?.lowercased() else { return false }
            return scheme == "http" || scheme == "https"
        }

        private static func isGoogleSignIn(_ request: URLRequest) -> Bool {
            guard let url = request.url,
                  url.scheme?.lowercased() == "https",
                  url.host?.lowercased() == "accounts.google.com" else { return false }
            return url.path.hasPrefix("/o/oauth2/") || url.path.hasPrefix("/signin/")
        }

        /// Errors
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            Task { @MainActor in
                viewModel.handleLoadFailure(error)
            }
        }

        /// Private API For adding Context Menu to WebKit
        @MainActor
        func _webView(
            _ webView: WKWebView!,
            getContextMenuFromProposedMenu menu: NSMenu!,
            forElement element: _WKContextMenuElementInfo!,
            userInfo: (any NSSecureCoding)!
        ) async -> NSMenu? {
            guard let menu else { return nil }

            if let openLinkItem = menu.items.first(where: { $0.title == "Open Link"}) {
                let index = menu.index(of: openLinkItem)

                let item = NSMenuItem(
                    title: "Open Link In New Tab",
                    action: #selector(openLinkInNewTab(_:)),
                    keyEquivalent: ""
                )
                item.target = self
                item.representedObject = element?.hitTestResult.absoluteLinkURL

                menu.insertItem(item, at: index + 1)
            }

            return menu
        }

        @objc private func openLinkInNewTab(_ sender: NSMenuItem) {
            guard let url = sender.representedObject as? URL else { return }
            onOpenLinkInNewTab(url)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            Task { @MainActor in
                viewModel.handleLoadFailure(error)
            }
        }

        /// Navigation Did Finish
        /// - Tag: WKNavigationDelegate_didFinishNavigation
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            passwordManager.dismissFillSuggestion(for: viewModel.id)
            Task { @MainActor in
                viewModel.showError = false
                viewModel.blockedGoogleSignIn = false
                viewModel.refreshFaviconURL()
                viewModel.attachOutlookScripts()
                viewModel.attachFillFocusedFieldScript()
                viewModel.loadPageColor()
                viewModel.loadPID()

                guard let url = webView.url else { return }
                let title = webView.title ?? url.host() ?? url.absoluteString

                viewModel.recordHistory(url: url, title: title)
            }
        }
    }
}

extension WebView.Coordinator: WKScriptMessageHandler {

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard message.name == "comfyPasswordManager",
              message.frameInfo.isMainFrame,
              message.frameInfo.securityOrigin.protocol == "https",
              let payload = message.body as? [String: Any],
              let type = payload["type"] as? String else { return }

        let host = message.frameInfo.securityOrigin.host
        switch type {
        case "focus":
            if let focus = payload["focus"] as? [String: Any] {
                passwordManager.handleFocus(focus, host: host, webViewID: viewModel.id)
            }
        case "blur":
            passwordManager.handleBlur(payload, webViewID: viewModel.id)
        case "rect":
            passwordManager.updateFieldRect(payload, webViewID: viewModel.id)
        case "submit":
            guard let submission = payload["submission"] as? [String: Any],
                  let password = submission["password"] as? String,
                  !password.isEmpty else { return }
            passwordManager.showSavePasswordPrompt(
                host,
                submission["username"] as? String,
                password
            )
        default:
            break
        }
    }

    private func attachUserScripts(to webView: WKWebView) {
        attachPasswordManagerScript(to: webView)
    }

    private func attachPasswordManagerScript(to webView: WKWebView) {
        guard let text = getScript(forResource: "passwordManager", withExtension: "js") else {
            return
        }

        let world = WKContentWorld.world(
            name: "ComfyPortalPasswordManager"
        )

        let script = WKUserScript(
            source: text,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true,
            in: world
        )
        addUserScriptIfNeeded(script, to: webView.configuration.userContentController)
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "comfyPasswordManager", contentWorld: world)
        webView.configuration.userContentController.add(self, contentWorld: world, name: "comfyPasswordManager")
    }

    private func getScript(forResource resource: String, withExtension `extension`: String) -> String? {
        guard let url = Bundle.main.url(
            forResource: resource,
            withExtension: `extension`,
        ) else {
            print("Couldnt Find \(resource).\(`extension`)")
            return nil
        }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            print("Couldnt convert \(resource).\(`extension`) to text")
            return nil
        }
        return text
    }

    private func addUserScriptIfNeeded(
        _ script: WKUserScript,
        to controller: WKUserContentController
    ) {
        guard !controller.userScripts.contains(where: {
            $0.source == script.source &&
            $0.injectionTime == script.injectionTime &&
            $0.isForMainFrameOnly == script.isForMainFrameOnly
        }) else { return }

        controller.addUserScript(script)
    }
}
