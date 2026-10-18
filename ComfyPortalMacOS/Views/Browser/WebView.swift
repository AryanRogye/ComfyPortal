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
    @Bindable var webDownloadManager: WebDownloadManager
    @Bindable var blockStatsStore: BlockStatsStore
    let viewModel: WebViewModel
    let onFocus: (Bool) -> Void
    let onFinishDownload: (CGPoint, URL) -> Void

    func makeNSView(context: Context) -> NSView {
        let container = NSView()
        let webView = viewModel.webView

        webView.onFocus = onFocus

        context.coordinator.attach(to: webView)

        webView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(webView)

        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            webView.topAnchor.constraint(equalTo: container.topAnchor),
            webView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        return container
    }

    func updateNSView(_ uiView: NSView, context: Context) {
        viewModel.webView.onFocus = onFocus
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onOpenLinkInNewTab: { url in
                tabManager.addTab(switchTo: true, loadingUrl: url)
            },
            onFinishDownload: onFinishDownload,
            passwordManager: passwordManager,
            webDownloadManager: webDownloadManager,
            blockStatsStore: blockStatsStore,
            viewModel: viewModel
        )
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        let webView = coordinator.viewModel.webView
        // Tab changes can mount a new wrapper around the same WKWebView
        // before SwiftUI dismantles the old one. Only its current owner may
        // remove delegates, message handlers, or the active video styling.
        guard webView.navigationDelegate === coordinator else { return }
        // The tab's model owns the page beyond this wrapper's lifetime.
        // Detaching it must preserve navigation, title, and page state.
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.onFocus = nil

        let world = WKContentWorld.world(name: "ComfyPortalPasswordManager")

        webView.configuration.userContentController.removeScriptMessageHandler(forName: "comfyPasswordManager", contentWorld: world)
    }

    // MARK: – Web View Delegates

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {

        let viewModel: WebViewModel
        var isPlayingVideo: Bool = false
        let onOpenLinkInNewTab: (URL) -> Void
        let onFinishDownload: (CGPoint, URL) -> Void
        let passwordManager: PasswordManager
        let webDownloadManager: WebDownloadManager
        let blockStatsStore: BlockStatsStore
        private var videoFrame: WKFrameInfo?

        private var locationWhereDownloadRequested: CGPoint?
        private var downloadDestinations: [ObjectIdentifier: URL] = [:]

        init(
            onOpenLinkInNewTab: @escaping (URL) -> Void,
            onFinishDownload: @escaping (CGPoint, URL) -> Void,
            passwordManager: PasswordManager,
            webDownloadManager: WebDownloadManager,
            blockStatsStore: BlockStatsStore,
            viewModel: WebViewModel
        ) {
            self.onOpenLinkInNewTab = onOpenLinkInNewTab
            self.onFinishDownload = onFinishDownload
            self.passwordManager = passwordManager
            self.webDownloadManager = webDownloadManager
            self.blockStatsStore = blockStatsStore
            self.viewModel = viewModel
            super.init()
        }

    }
}

// MARK: - WebViewContainer
class WebViewContainer: WKWebView {

    var onFocus: ((Bool) -> Void)?

    override init(frame: CGRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frame, configuration: configuration)
        /// Private API exposed through WebKit Fork
        _setShouldSuppressFirstResponderChanges(true)
        allowsMagnification = true
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }

    /// Triggers when a webview is active
    override func becomeFirstResponder() -> Bool {
        let success = super.becomeFirstResponder()

        if success {
            onFocus?(true)
        }

        return success
    }

    /// Triggers when a webview is not active anymore
    override func resignFirstResponder() -> Bool {
        let success = super.resignFirstResponder()

        if success {
            onFocus?(false)
        }

        return success
    }
}

extension WebView.Coordinator {
    func attach(to webView: WKWebView) {
        webView.navigationDelegate = self
        webView.uiDelegate = self
        attachUserScripts(to: webView)
    }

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
        /// download requested
        if navigationAction.shouldPerformDownload {
            decisionHandler(.download)
            return
        }

        // Let eligible new-window requests reach the UI delegate. WebKit
        // checks user interaction for window.open() because this web view
        // has javaScriptCanOpenWindowsAutomatically disabled.
        if navigationAction.targetFrame == nil {
            decisionHandler(WebPopupPresenter.canOpen(navigationAction) ? .allow : .cancel)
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
        if !navigationResponse.canShowMIMEType {
            return .download
        }

        return .allow
    }

    /// Keep ordinary target=_blank links in this tab while preserving
    /// separate browsing contexts for scripted sign-in windows.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        viewModel.popupPresenter.handleNewWindow(
            from: webView,
            configuration: configuration,
            navigationAction: navigationAction,
            windowFeatures: windowFeatures
        )
    }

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
    /// - Tag: WKNavigationDelegate_didFinishNavigation_ns
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        passwordManager.dismissFillSuggestion(for: viewModel.id)
        Task { @MainActor in
            viewModel.clearError()
            viewModel.refreshFaviconURL()
            viewModel.loadPageColor()
            viewModel.loadPID()

            guard let url = webView.url else { return }
            let title = webView.title ?? url.host() ?? url.absoluteString

            if !viewModel.isSearchFocused  {
                viewModel.search = url.absoluteString
            }
            viewModel.recordHistory(url: url, title: title)
        }
    }
}

// MARK: - Scriping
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
                password,
                webViewID: viewModel.id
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

// MARK: - Downloads
extension WebView.Coordinator: WKDownloadDelegate {

    /// Download initiated by a navigation action
    /// assigns download delegate to itself
    func webView(
        _ webView: WKWebView,
        navigationAction: WKNavigationAction,
        didBecome download: WKDownload
    ) {
        if let window = webView.window {
            locationWhereDownloadRequested = window.convertPoint(
                fromScreen: NSEvent.mouseLocation
            )
        }

        download.delegate = self
    }

    /// Download initiated after getting a response
    /// assigns download delegate to itself
    func webView(
        _ webView: WKWebView,
        navigationResponse: WKNavigationResponse,
        didBecome download: WKDownload
    ) {
        if let window = webView.window {
            let point = window.convertPoint(
                fromScreen: NSEvent.mouseLocation
            )

            let height = window.contentView?.bounds.height ?? 0

            locationWhereDownloadRequested = CGPoint(
                x: point.x,
                y: height - point.y
            )
        }

        download.delegate = self
    }

    /// Download finished clear download delegate
    func downloadDidFinish(_ download: WKDownload) {
        let id = ObjectIdentifier(download)

        if let url = downloadDestinations.removeValue(forKey: id) {
            if let locationWhereDownloadRequested {
                onFinishDownload(locationWhereDownloadRequested, url)
                self.locationWhereDownloadRequested = nil
            }

            webDownloadManager.storeSessionUrl(url)
        }

        download.delegate = nil
    }

    /// Download failed clear download delegate
    func download(
        _ download: WKDownload,
        didFailWithError error: Error,
        resumeData: Data?
    ) {

        downloadDestinations.removeValue(
            forKey: ObjectIdentifier(download)
        )

        download.delegate = nil
    }

    func download(
        _ download: WKDownload,
        didReceiveFinalURL url: URL
    ) {
        downloadDestinations.removeValue(
            forKey: ObjectIdentifier(download)
        )

        if let locationWhereDownloadRequested {
            onFinishDownload(locationWhereDownloadRequested, url)
            self.locationWhereDownloadRequested = nil
        }
        webDownloadManager.storeSessionUrl(url)
    }

    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String
    ) async -> URL? {

        let destination: URL?

        if let downloadURL = webDownloadManager.downloadURL {
            destination = uniqueDownloadURL(
                in: downloadURL,
                filename: suggestedFilename
            )
        } else {

            let panel = NSSavePanel()
            panel.nameFieldStringValue = suggestedFilename
            panel.canCreateDirectories = true

            destination = await panel.begin() == .OK ? panel.url : nil
        }

        if let destination {
            downloadDestinations[ObjectIdentifier(download)] = destination
        }

        return destination

    }

    private func uniqueDownloadURL(
        in directory: URL,
        filename: String
    ) -> URL {
        let fileManager = FileManager.default

        let original = directory.appendingPathComponent(filename)
        guard fileManager.fileExists(atPath: original.path) else {
            return original
        }

        let name = original.deletingPathExtension().lastPathComponent
        let ext = original.pathExtension

        var index = 1

        while true {
            let newName = ext.isEmpty
            ? "\(name) (\(index))"
            : "\(name) (\(index)).\(ext)"

            let candidate = directory.appendingPathComponent(newName)

            if !fileManager.fileExists(atPath: candidate.path) {
                return candidate
            }

            index += 1
        }
    }
}
