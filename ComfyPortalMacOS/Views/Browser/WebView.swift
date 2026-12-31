//
//  WebView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI
import WebKit
import CoreServices

/// Bridges a `WKWebView` from `WebViewModel` into SwiftUI.
struct WebView: NSViewRepresentable {

    @Bindable var tabManager: TabManager
    @Bindable var passwordManager: PasswordManager
    @Bindable var webDownloadManager: WebDownloadManager
    @Bindable var blockStatsStore: BlockStatsStore
    let viewModel: WebViewModel
    let onFocus: (Bool) -> Void
    let onFinishDownload: (CGPoint, URL) -> Void
    let onOpenUrl: (WKWebViewConfiguration) -> WKWebView?
    let didJustNavigateTo: (URL, String?) -> Void
    let didJustShiftClickOver: (PeekConfig) -> Void
    let returnToOriginalTabFromPictureInPicture: () -> Void

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {}
}

extension WebView {
    func makeNSView(context: Context) -> NSView {
        let container = WebViewHost()
        let webView = viewModel.webView

        guard let webView else { return NSView() }

        if let url = viewModel.currentURL {
            didJustNavigateTo(url, viewModel.pageTitle)
        }

        webView.onFocus = onFocus
        webView.pendingClick = context.coordinator.setPendingClick

        context.coordinator.attach(to: webView)

        webView.translatesAutoresizingMaskIntoConstraints = true
        webView.autoresizingMask = [.width, .height]
        container.addSubview(webView)
        viewModel.reattachWebInspectorToCurrentHost()
        container.needsLayout = true

        return container
    }
}

extension WebView {
    func updateNSView(_ uiView: NSView, context: Context) {
        viewModel.webView?.onFocus = onFocus
    }
}

extension WebView {
    func makeCoordinator() -> Coordinator {
        Coordinator(
            onOpenLinkInNewTab: { url, isPrivate in
                if isPrivate {
                    tabManager.addTab(isPrivate: true, switchTo: true, loadingUrl: url)
                } else {
                    tabManager.addTab(isPrivate: tabManager.activeTab?.isPrivate ?? false, switchTo: true, loadingUrl: url)
                }
            },
            onOpenLinkInSplitView: { url in
                tabManager.splitTab(url)
            },
            onFinishDownload: onFinishDownload,
            onOpenUrl: onOpenUrl,
            didJustNavigateTo: didJustNavigateTo,
            didJustShiftClickOver: didJustShiftClickOver,
            returnToOriginalTabFromPictureInPicture: returnToOriginalTabFromPictureInPicture,
            passwordManager: passwordManager,
            webDownloadManager: webDownloadManager,
            blockStatsStore: blockStatsStore,
            viewModel: viewModel
        )
    }
}

extension WebView {
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKNavigationDelegatePrivate, WKUIDelegatePrivate, _WKResourceLoadDelegate {

        let viewModel: WebViewModel
        var isPlayingVideo: Bool = false
        let onOpenLinkInNewTab: (URL, Bool) -> Void
        let onOpenLinkInSplitView: (URL) -> Void
        let onFinishDownload: (CGPoint, URL) -> Void
        let onOpenUrl: (WKWebViewConfiguration) -> WKWebView?
        let didJustNavigateTo: (URL, String?) -> Void
        let didJustShiftClickOver: (PeekConfig) -> Void
        let returnToOriginalTabFromPictureInPicture: () -> Void
        let passwordManager: PasswordManager
        let webDownloadManager: WebDownloadManager
        let blockStatsStore: BlockStatsStore
        private var videoFrame: WKFrameInfo?

        private var downloadDestinations: [ObjectIdentifier: URL] = [:]
        private var downloadLocations: [ObjectIdentifier: CGPoint] = [:]
        private var pendingClick: CGPoint?
        private var lastHitTestElementPoint: CGRect = .zero

        init(
            onOpenLinkInNewTab: @escaping (URL, Bool) -> Void,
            onOpenLinkInSplitView: @escaping (URL) -> Void,
            onFinishDownload: @escaping (CGPoint, URL) -> Void,
            onOpenUrl: @escaping (WKWebViewConfiguration) -> WKWebView?,
            didJustNavigateTo: @escaping (URL, String?) -> Void,
            didJustShiftClickOver: @escaping (PeekConfig) -> Void,
            returnToOriginalTabFromPictureInPicture: @escaping () -> Void,
            passwordManager: PasswordManager,
            webDownloadManager: WebDownloadManager,
            blockStatsStore: BlockStatsStore,
            viewModel: WebViewModel
        ) {
            self.onOpenLinkInNewTab = onOpenLinkInNewTab
            self.onOpenLinkInSplitView = onOpenLinkInSplitView
            self.onFinishDownload = onFinishDownload
            self.onOpenUrl = onOpenUrl
            self.didJustNavigateTo = didJustNavigateTo
            self.didJustShiftClickOver = didJustShiftClickOver
            self.returnToOriginalTabFromPictureInPicture = returnToOriginalTabFromPictureInPicture
            self.passwordManager = passwordManager
            self.webDownloadManager = webDownloadManager
            self.blockStatsStore = blockStatsStore
            self.viewModel = viewModel
            super.init()
        }

        func attach(to webView: WKWebView) {
            webView.navigationDelegate = self
            webView.uiDelegate = self
            webView._resourceLoadDelegate = self
            attachUserScripts(to: webView)
        }

        public func setPendingClick(_ point: CGPoint) {
            self.pendingClick = point
        }
    }
}

extension WebView.Coordinator {

    /// Delegate function gets called when network filters get triggered
    func webView(_ webView: WKWebView, didJustBlock blockedURL: URL) {
        blockStatsStore.add(blockedURL)
    }

    /// Turns user-tapped universal links into programmatic web view loads.
    /// This keeps associated links, such as x.com, from opening their app.
    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {

        /// if a link is pressed, is holding shift and is not working in the background
        if navigationAction.navigationType == .linkActivated, ModifierMonitor.shared.isHoldingShift, !viewModel.isWorkingInBackground {
            /// if we did shift click and is loading we just keep still till it is done loading
            if webView.isLoading {
                decisionHandler(.cancel)
                return
            }
            if let url = navigationAction.request.url, let color = viewModel.dominantColorInPage {
                self.didJustShiftClickOver(.init(
                    shiftClickedUrl: url,
                    shiftClickedRect: lastHitTestElementPoint,
                    backgroundColor: .init(nsColor: color)
                ))
                decisionHandler(.cancel)
                return
            }
        }

        if viewModel.webView === webView, navigationAction.targetFrame?.isMainFrame == true {
            let type = switch navigationAction.navigationType {
            case .linkActivated: "linkActivated"
            case .formSubmitted: "formSubmitted"
            case .backForward: "backForward"
            case .reload: "reload"
            case .formResubmitted: "formResubmitted"
            case .other: "other"
            @unknown default: "unknown(\(navigationAction.navigationType.rawValue))"
            }
            viewModel.logNavigation(
                "Main-frame navigation requested type=\(type) sameURL=\(navigationAction.request.url == webView.backForwardList.currentItem?.url)"
            )
        }

        /// download requested
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }

        /// Handle external app URL schemes
        if let url = navigationAction.request.url,
           let scheme = url.scheme?.lowercased(),
           !["http", "https", "about", "blob", "data", "file", "javascript"].contains(scheme),
           let applicationURL = NSWorkspace.shared.urlForApplication(toOpen: url) {

            decisionHandler(.cancel)

            let alert = NSAlert()
            alert.messageText = "Open External Application?"
            alert.informativeText = "This website wants to open \(applicationURL.deletingPathExtension().lastPathComponent)."
            alert.addButton(withTitle: "Open")
            alert.addButton(withTitle: "Cancel")

            if alert.runModal() == .alertFirstButtonReturn {
                NSWorkspace.shared.open(url)
            }

            return
        }

        // Let eligible new-window requests reach the UI delegate. WebKit
        // checks user interaction for window.open() because this web view
        // has javaScriptCanOpenWindowsAutomatically disabled.
        if navigationAction.targetFrame == nil {
            let canOpen = WebPopupPresenter.canOpen(navigationAction)
            viewModel.logNavigation(
                "New window requested type=\(navigationAction.navigationType.rawValue) method=\(navigationAction.request.httpMethod ?? "unknown") scheme=\(navigationAction.request.url?.scheme ?? "unknown") allowed=\(canOpen)"
            )
            decisionHandler(canOpen ? .allow : .cancel)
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

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse
    ) async -> WKNavigationResponsePolicy {
        if WebDownloadManager.shouldDownload(navigationResponse.response,
            canShowMIMEType: navigationResponse.canShowMIMEType) {
            return .download
        }

        return .allow
    }

    private static func isWebRequest(_ request: URLRequest) -> Bool {
        guard let scheme = request.url?.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }

    /// Keep ordinary target=_blank links in this tab while preserving
    /// separate browsing contexts for scripted sign-in windows.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        let result = viewModel.popupPresenter.handleNewWindow(
            from: webView,
            configuration: configuration,
            navigationAction: navigationAction,
            windowFeatures: windowFeatures
        )
        switch result {
        case .rejected, .handled:
            return nil
        case .openInTab:
            return onOpenUrl(configuration)
        case .popup(let webView):
            return webView
        }
    }

    /// Open Finder To Pick File
    func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo
    ) async -> [URL]? {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = parameters.allowsDirectories

        return await panel.begin() == .OK ? panel.urls : nil
    }

    /// Audio and Video capture permissions
    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        decisionHandler(.prompt)
    }

    /// Location Permissions
    func webView(
        _ webView: WKWebView,
        requestGeolocationPermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        decisionHandler: @escaping (WKPermissionDecision) -> Void
    ) {
        decisionHandler(.prompt)
    }

    /// Navigation Did Finish
    /// - Tag: WKNavigationDelegate_didFinishNavigation_ns
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard viewModel.webView === webView else { return }
        viewModel.logNavigation("Main-frame navigation finished")
        passwordManager.dismissFillSuggestion(for: viewModel.id)
        viewModel.clearError()
        viewModel.refreshFaviconURL()
        viewModel.updateWebAppearance()
        viewModel.loadPID()
        viewModel.navigationDidFinish()

        guard let url = webView.url else { return }
        let title = webView.title ?? url.host() ?? url.absoluteString

        viewModel.recordHistory(url: url, title: title)
    }

    /// Private Navigation Delegate Function To Store Into History
    func _webView(_ webView: WKWebView!, navigation: WKNavigation!, didSameDocumentNavigation navigationType: _WKSameDocumentNavigationType) {
        guard let webView else { return }
        if viewModel.webView === webView {
            viewModel.logNavigation("Same-document navigation type=\(navigationType.rawValue)")
        }
        guard let url = webView.url else { return }
        didJustNavigateTo(url, webView.title)
    }

    /// Private Size UI Delegate Function
    func _webView(_ webView: WKWebView!, getWindowFrameWithCompletionHandler completionHandler: ((CGRect) -> Void)!) {
        completionHandler(webView.window?.frame ?? .zero)
    }

    func _webView(_ webview: WKWebView!, mouseDidMoveOverElement hitTestResult: _WKHitTestResult!, with flags: NSEvent.ModifierFlags, userInfo: (any NSSecureCoding)!) {
        guard let hitTestResult, let contentView = webview.window?.contentView else { return }

        /// Window coordinates always have a bottom-left origin, no matter which
        /// views are flipped. Flip into top-left (SwiftUI) coordinates ourselves.
        /// e.g. content height 900, link maxY 700 in window -> y = 200 from the top
        let rectInWindow = webview.convert(hitTestResult.elementBoundingBox, to: nil)
        let contentInWindow = contentView.convert(contentView.bounds, to: nil)

        self.lastHitTestElementPoint = CGRect(
            x: rectInWindow.minX - contentInWindow.minX,
            y: contentInWindow.maxY - rectInWindow.maxY,
            width: rectInWindow.width,
            height: rectInWindow.height
        )
    }

    func _webView(_ webView: WKWebView!, didReceiveConsoleLogForTesting log: String!) {
        guard let log else { return }
        viewModel.addConsoleMessage(log)
    }

    func webView(_ webView: WKWebView, resourceLoad: _WKResourceLoadInfo, didSend request: URLRequest) {
        viewModel.didMakeNetworkRequest(resourceLoad: resourceLoad, request: request)
    }

    func webView(_ webView: WKWebView, resourceLoad: _WKResourceLoadInfo, didCompleteWithError error: (any Error)?, response: URLResponse?) {
        viewModel.didFinishNetworkRequest(resourceLoad: resourceLoad, response: response, error: error)
    }

    func _webViewFullscreenMayReturn(toInline webView: WKWebView!) {
        self.returnToOriginalTabFromPictureInPicture()
    }

    func _webView(_ webView: WKWebView!, updatedAppBadge badge: NSNumber!, from origin: WKSecurityOrigin!) {
        guard let badge else { return }
        viewModel.badgeCount = Int(badge.uint64Value)
    }

    func _webView(_ webView: WKWebView!, runBeforeUnloadConfirmPanelWithMessage message: String!, initiatedByFrame frame: WKFrameInfo!, completionHandler: ((Bool) -> Void)!) {
        let alert = NSAlert()
        alert.messageText = "Leave this page?"
        alert.informativeText = "Changes you made may not be saved."
        alert.addButton(withTitle: "Leave")
        alert.addButton(withTitle: "Stay")

        let shouldLeave = alert.runModal() == .alertFirstButtonReturn

        completionHandler(shouldLeave)

        if !shouldLeave {
            webView.stopLoading()
        }
    }
}

// MARK: - Alerts
extension WebView.Coordinator {
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo) async {
        let alert = NSAlert()
        alert.messageText = frame.request.url?.host ?? "Website"
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo) async -> Bool {
        let alert = NSAlert()

        alert.messageText = frame.request.url?.host ?? "Website"
        alert.informativeText = message

        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")

        return alert.runModal() == .alertFirstButtonReturn
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo) async -> String? {
        let alert = NSAlert()

        alert.messageText = frame.request.url?.host ?? "Website"
        alert.informativeText = prompt

        let textField = NSTextField(
            frame: NSRect(x: 0, y: 0, width: 250, height: 24)
        )

        textField.stringValue = defaultText ?? ""

        alert.accessoryView = textField
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Cancel")

        alert.window.initialFirstResponder = textField

        return alert.runModal() == .alertFirstButtonReturn
        ? textField.stringValue
        : nil
    }
}

// MARK: - Context Menu
extension WebView.Coordinator {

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

            let openLinkInNewTab = NSMenuItem(
                title: "Open Link in New Tab",
                action: #selector(openLinkInNewTab(_:)),
                keyEquivalent: ""
            )
            openLinkInNewTab.target = self
            openLinkInNewTab.representedObject = element?.hitTestResult.absoluteLinkURL

            menu.insertItem(openLinkInNewTab, at: index + 1)
        }

        if let openLinkInNewWindow = menu.items.first(where: { $0.title == "Open Link in New Window"}) {
            var index = menu.index(of: openLinkInNewWindow)

            let openLinkInSplitView = NSMenuItem(
                title: "Open Link In Split View",
                action: #selector(openLinkInSplitView(_:)),
                keyEquivalent: "",
            )
            openLinkInSplitView.target = self
            openLinkInSplitView.representedObject = element?.hitTestResult.absoluteLinkURL

            menu.insertItem(openLinkInSplitView, at: index + 1)

            index = index + 1

            let openLinkInPrivateTab = NSMenuItem(
                title: "Open Link In Private Tab",
                action: #selector(openLinkInPrivateTab(_:)),
                keyEquivalent: ""
            )
            openLinkInPrivateTab.target = self
            openLinkInPrivateTab.representedObject = element?.hitTestResult.absoluteLinkURL
            menu.insertItem(openLinkInPrivateTab, at: index + 1)
        }

        return menu
    }

    @objc private func openLinkInSplitView(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        onOpenLinkInSplitView(url)
    }

    @objc private func openLinkInNewTab(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        onOpenLinkInNewTab(url, false)
    }

    @objc private func openLinkInPrivateTab(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        onOpenLinkInNewTab(url, true)
    }
}

// MARK: - Scriping
extension WebView.Coordinator: WKScriptMessageHandler {

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {

        /// Incomplete For Now
        if message.name == "notificationPermission" {
            print("Got Request For Notifications")
//            Task {
//                if await WebNotificationService.shared.isGranted() {
//                    await WebNotificationService.shared.createNotification(title: "ComfyPortal", body: "NOTI IS WORKING")
//                } else {
//                    print("Not Granted")
//                }
//            }
            return
        }

        if message.name == "passkeyRequestGuard" {
            logPasskeyRequest(message)
            return
        }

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
        case "username":
            guard let username = payload["username"] as? String else { return }
            passwordManager.rememberUsername(username, host: host, webViewID: viewModel.id)
        case "submit":
            guard let submission = payload["submission"] as? [String: Any],
                  let password = submission["password"] as? String,
                  !password.isEmpty else { return }
            passwordManager.showSavePasswordPrompt(
                host,
                submission["username"] as? String,
                password,
                webViewID: viewModel.id
            )
        default:
            break
        }
    }

    private func attachUserScripts(to webView: WKWebView) {
        attachPasswordManagerScript(to: webView)
        attachNotificationInterceptor(to: webView)
        attachPasskeyRequestGuard(to: webView)
    }

    /// Logs what `passkeyRequestGuard.js` reports, for example:
    /// `blocked host=github.com frame=main`
    private func logPasskeyRequest(_ message: WKScriptMessage) {
        guard !viewModel.isPrivate,
              let body = message.body as? [String: Any],
              let event = body["event"] as? String,
              ["installed", "started", "succeeded", "failed", "blocked", "heldAutofill"].contains(event)
        else { return }

        /// The page controls this text, so keep it short and on one line.
        let detail = (body["detail"] as? String ?? "")
            .prefix(200)
            .components(separatedBy: .newlines)
            .joined(separator: " ")
        let host = message.frameInfo.securityOrigin.host
        let frame = message.frameInfo.isMainFrame ? "main" : "iframe"

        AppLogging[.passkeys].log(
            "\(event) host=\(host) frame=\(frame)" + (detail.isEmpty ? "" : " detail=\(detail)")
        )
    }

    private func attachPasskeyRequestGuard(to webView: WKWebView) {
        guard let text = getScript(
            forResource: "passkeyRequestGuard",
            withExtension: "js"
        ) else {
            return
        }

        let controller = webView.configuration.userContentController

        addUserScriptIfNeeded(
            WKUserScript(
                source: text,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: false,
                in: .page
            ),
            to: controller
        )

        controller.removeScriptMessageHandler(
            forName: "passkeyRequestGuard",
            contentWorld: .page
        )

        controller.add(
            self,
            contentWorld: .page,
            name: "passkeyRequestGuard"
        )
    }

    private func attachNotificationInterceptor(to webView: WKWebView) {
        guard let text = getScript(
            forResource: "notificationInterceptor",
            withExtension: "js"
        ) else {
            return
        }

        let controller = webView.configuration.userContentController

        /// Goes through `addUserScriptIfNeeded` because this runs every time the
        /// web view is attached (tab switch, split). A second copy of the script
        /// throws "Can't create duplicate variable: 'originalRequestPermission'".
        addUserScriptIfNeeded(
            WKUserScript(
                source: text,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true,
                in: .page
            ),
            to: controller
        )

        controller.removeScriptMessageHandler(
            forName: "notificationPermission",
            contentWorld: .page
        )

        controller.add(
            self,
            contentWorld: .page,
            name: "notificationPermission"
        )
    }

    private func attachPasswordManagerScript(to webView: WKWebView) {
        guard let text = getScript(forResource: "passwordManager", withExtension: "js") else {
            return
        }
        attach(script: text, to: webView, inWorld: "ComfyPortalPasswordManager", scriptName: "comfyPasswordManager")
    }

    private func attach(script: String, to webView: WKWebView, inWorld world : String, scriptName: String) {
        let world = WKContentWorld.world(
            name: world
        )

        let script = WKUserScript(
            source: script,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true,
            in: world
        )
        addUserScriptIfNeeded(script, to: webView.configuration.userContentController)
        webView.configuration.userContentController.removeScriptMessageHandler(forName: scriptName, contentWorld: world)
        webView.configuration.userContentController.add(self, contentWorld: world, name: scriptName)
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

    /// Script Helper
    private func getScript(forResource resource: String, withExtension `extension`: String) -> String? {
        guard let url = Bundle.main.url(
            forResource: resource,
            withExtension: `extension`,
        ) else {
            print("cant find script")
            return nil
        }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            print("cant convert to text")
            return nil
        }
        return text
    }
}

// MARK: - Downloads
extension WebView.Coordinator: WKDownloadDelegate {
    /// Download initiated by a navigation action
    /// assigns download delegate to itself
    /// we assign `locationWhereDownloadRequested`
    /// so we know where the download started from
    func webView(
        _ webView: WKWebView,
        navigationAction: WKNavigationAction,
        didBecome download: WKDownload
    ) {
        if let point = pendingClick {
            let id = ObjectIdentifier(download)
            self.downloadLocations[id] = point
            self.pendingClick = nil
        }

        download.delegate = self
        webDownloadManager.retain(download, delegate: self)
    }

    /// Download initiated after getting a response
    /// assigns download delegate to itself
    /// we assign `locationWhereDownloadRequested`
    /// so we know where the download started from
    /// This is the first thing that gets called when a download is pressed
    func webView(
        _ webView: WKWebView,
        navigationResponse: WKNavigationResponse,
        didBecome download: WKDownload
    ) {
        if let point = pendingClick {
            let id = ObjectIdentifier(download)
            self.downloadLocations[id] = point
            self.pendingClick = nil
        }

        download.delegate = self
        webDownloadManager.retain(download, delegate: self)
    }

    private func markDownloadFinished(for download: WKDownload) {
        let id = ObjectIdentifier(download)

        let url = downloadDestinations.removeValue(forKey: id)
        let point = downloadLocations.removeValue(forKey: id)

        guard let url else { return }

        // WebKit's download process can leave the quarantine agent blank. Record
        // the browser identity before exposing the file to Finder or the user.
        do {
            let fileURL = url as NSURL
            var existingProperties: AnyObject?
            try fileURL.getResourceValue(&existingProperties, forKey: .quarantinePropertiesKey)
            var properties = existingProperties as? [String: Any] ?? [:]
            properties[kLSQuarantineAgentNameKey as String] =
                Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "ComfyPortal"
            properties[kLSQuarantineAgentBundleIdentifierKey as String] = Bundle.main.bundleIdentifier
            properties[kLSQuarantineTypeKey as String] = kLSQuarantineTypeWebDownload as String
            if let sourceURL = download.originalRequest?.url {
                properties[kLSQuarantineDataURLKey as String] = sourceURL
            }
            try fileURL.setResourceValue(properties, forKey: .quarantinePropertiesKey)
        } catch {
            NSLog("Could not record download quarantine metadata for %@: %@", url.path, error.localizedDescription)
        }

        webDownloadManager.releaseDestination(url)

        if let point {
            onFinishDownload(point, url)
        }

        /// store the url so we can see it in the list
        webDownloadManager.storeSessionUrl(url)
    }

    /// Download finished clear download delegate
    func downloadDidFinish(_ download: WKDownload) {
        markDownloadFinished(for: download)

        download.delegate = nil
        webDownloadManager.release(download)
    }

    /// Download failed clear download delegate
    func download(
        _ download: WKDownload,
        didFailWithError error: Error,
        resumeData: Data?
    ) {
        let id = ObjectIdentifier(download)
        if let url = downloadDestinations.removeValue(forKey: id) {
            webDownloadManager.releaseDestination(url)
        }
        downloadLocations.removeValue(forKey: id)

        download.delegate = nil
        webDownloadManager.release(download)
    }

    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String
    ) async -> URL? {
        let destination: URL?

        if let downloadURL = webDownloadManager.downloadURL {
            destination = webDownloadManager.reserveDestination(
                in: downloadURL,
                filename: suggestedFilename
            )
        } else {
            let panel = NSSavePanel()
            panel.nameFieldStringValue = suggestedFilename
            panel.canCreateDirectories = true

            if await panel.begin() == .OK, let selectedURL = panel.url {
                destination = webDownloadManager.reserveDestination(
                    in: selectedURL.deletingLastPathComponent(),
                    filename: selectedURL.lastPathComponent
                )
            } else {
                destination = nil
            }
        }

        if let destination {
            downloadDestinations[ObjectIdentifier(download)] = destination
        }

        return destination
    }
}

// MARK: - Errors
extension WebView.Coordinator {

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard viewModel.webView === webView else { return }
        viewModel.handleLoadFailure(error, phase: "provisional")
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        guard viewModel.webView === webView else { return }
        viewModel.handleLoadFailure(error, phase: "committed")
    }

    /// Handling termination here prevents WebKit from silently reloading the page.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        handleWebContentProcessTermination(in: webView, reason: "unavailable")
    }

    /// ComfyWebKit reports a more specific category than the public delegate callback.
    func _webView(_ webView: WKWebView, webContentProcessDidTerminateWith reason: _WKProcessTerminationReason) {
        let category = switch reason {
        case .exceededMemoryLimit: "memoryLimit"
        case .exceededCPULimit: "cpuLimit"
        case .requestedByClient: "clientRequested"
        case .crash: "crash"
        case .exceededSharedProcessCrashLimit: "sharedProcessCrashLimit"
        @unknown default: "unknown(\(reason.rawValue))"
        }
        handleWebContentProcessTermination(in: webView, reason: category)
    }

    private func handleWebContentProcessTermination(in webView: WKWebView, reason: String) {
        guard viewModel.webView === webView else { return }
        passwordManager.dismissFillSuggestion(for: viewModel.id)
        viewModel.handleWebContentProcessTermination(reason: reason)
    }

}
