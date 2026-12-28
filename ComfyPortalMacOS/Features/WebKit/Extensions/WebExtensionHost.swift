import Foundation
import WebKit
import LoggingCore

@MainActor
final class WebExtensionHost: NSObject, WKWebExtensionControllerDelegate, WKWebExtensionWindow {
    private static let safariExtensionScheme: String = {
        let scheme = "safari-web-extension"
        WKWebExtension.MatchPattern.registerCustomURLScheme(scheme)
        return scheme
    }()
    
    var contexts: [String: WKWebExtensionContext] = [:]
    private var openTabs: [WebExtensionTab] = []
    private weak var activeWebView: WKWebView?

    private var loadExtensionTask: Task<Void, Never>?
    private var nativeMessageBackoff = NativeMessageBackoff()

    public let onOpenNewTab: ((URL, Bool) -> (WebViewModel.ID)?)

    private let profile: BrowserProfile
    private let controller: WKWebExtensionController

    init(profile: BrowserProfile, onOpenNewTab: @escaping ((URL, Bool) -> (WebViewModel.ID)?)) {
        self.onOpenNewTab = onOpenNewTab
        self.profile = profile
        _ = Self.safariExtensionScheme

        let config = WKWebExtensionController.Configuration(identifier: profile.id)
        config.defaultWebsiteDataStore = profile.websiteDataStore()
        config.webViewConfiguration.applicationNameForUserAgent = "Version/18.6 Safari/605.1.15"
        self.controller = WKWebExtensionController(configuration: config)

        super.init()
        controller.delegate = self
        loadExtensionSync()
    }
}

// MARK: - Public API's
extension WebExtensionHost {

    func performAction(for bundleIdentifier: String) {
        guard let context = contexts[bundleIdentifier] else {
            return
        }

        let tab = openTabs.first {
            $0.webView === activeWebView
        }

        context.performAction(for: tab)
    }

    /// Function configures the `WKWebViewConfiguration` off the `WKWebView` to use the `WKWebExtensionController`
    public func configure(_ configuration: WKWebViewConfiguration) {
        configuration.webExtensionController = controller
    }

    public func register(id: WebViewModel.ID, _ webView: WKWebView) {
        guard !openTabs.contains(where: { $0.webView === webView }) else { return }
        let tab = WebExtensionTab(id: id, webView: webView, profile: profile)
        /// First tab means our single window just became usable, so tell WebKit
        /// it is open and focused. This is what makes `currentWindow` queries resolve.
        if openTabs.isEmpty {
            controller.didOpenWindow(self)
            controller.didFocusWindow(self)
        }
        openTabs.append(tab)
        controller.didOpenTab(tab)
        if activeWebView == nil {
            activate(webView)
        }
    }

    public func close(_ webView: WKWebView) {
        guard let index = openTabs.firstIndex(where: { $0.webView === webView }) else { return }
        let tab = openTabs.remove(at: index)
        controller.didCloseTab(tab, windowIsClosing: false)
        if activeWebView === webView { activeWebView = openTabs.first?.webView }
    }

    public func activate(_ webView: WKWebView) {
        guard let tab = openTabs.first(where: { $0.webView === webView }) else { return }
        let previous = openTabs.first(where: { $0.webView === activeWebView })
        activeWebView = webView
        controller.didActivateTab(tab, previousActiveTab: previous)
    }

    /// Unloads the extension and deletes its persistent WebKit storage
    /// (local/session/sync storage), so a reinstall starts clean.
    public func unloadExtensionAndRemoveItsData(_ bundleIdentifier: String) async throws {
        if let context = contexts[bundleIdentifier] {
            try controller.unload(context)
            contexts.removeValue(forKey: bundleIdentifier)
        }

        /// Match records by uniqueIdentifier instead of by context, so this still works
        /// after the context is unloaded or if it never loaded this launch.
        let dataTypes = WKWebExtensionController.allExtensionDataTypes
        let records = await controller.dataRecords(ofTypes: dataTypes)
        let recordsForExtension = records.filter { $0.uniqueIdentifier == bundleIdentifier }
        guard !recordsForExtension.isEmpty else { return }

        await controller.removeData(ofTypes: dataTypes, from: recordsForExtension)
    }
    
}

// MARK: - Loading Extensions
extension WebExtensionHost {

    /// non async loadExtension
    public func loadExtensionSync() {
        guard loadExtensionTask == nil else { return }
        loadExtensionTask = Task {
            await loadExtension()
        }
    }

    public func loadExtension() async {
        let installed = await WebExtensionDiscovery.installedExtensions()

        for install in installed {
            guard contexts[install.bundleIdentifier] == nil else {
                continue
            }

            do {
                let webExtension = try await WKWebExtension(resourceBaseURL: install.url)
                let context = Self.makeContext(for: webExtension, bundleIdentifier: install.bundleIdentifier)
                let expiration = Date.distantFuture
                context.grantedPermissions = Dictionary(
                    uniqueKeysWithValues: webExtension.requestedPermissions.map { ($0, expiration) }
                )
                context.grantedPermissionMatchPatterns = Dictionary(
                    uniqueKeysWithValues: webExtension.requestedPermissionMatchPatterns.map { ($0, expiration) }
                )
                try controller.load(context)
                contexts[install.bundleIdentifier] = context

                LoggingCore.shared.log("\(install.appName) loaded: \(webExtension.displayName ?? "unknown")", category: "\(install.appName)-Extension")
                for error in webExtension.errors + context.errors {
                    LoggingCore.shared.log("\(install.appName) warning: \(error.localizedDescription)", category: "\(install.appName)-Extension")
                }
            } catch {
                print("Failed To Load Extension \(install.appName): \(error.localizedDescription)")
            }
        }
    }

}

// MARK: - Needed For WebKit
extension WebExtensionHost {
    /// WebKit calls this, not us. It's how extensions find out which tabs are open.
    /// Deleting it won't cause a build error, but extensions could stop seeing tabs.
    func tabs(for context: WKWebExtensionContext) -> [any WKWebExtensionTab] {
        openTabs.filter { $0.webView != nil }
    }

    /// WebKit calls this, not us. It's how extensions know which tab you're on.
    /// If we don't know the active tab yet, we use the first one.
    func activeTab(for context: WKWebExtensionContext) -> (any WKWebExtensionTab)? {
        openTabs.first(where: { $0.webView === activeWebView }) ?? openTabs.first
    }

}

// MARK: - Helpers
extension WebExtensionHost {
    /// Gives Bitwarden the Safari extension origin its inline autofill menu accepts.
    static func makeContext(for webExtension: WKWebExtension, bundleIdentifier: String) -> WKWebExtensionContext {
        let context = WKWebExtensionContext(for: webExtension)
        context.uniqueIdentifier = bundleIdentifier

        if let host = context.baseURL.host,
           let safariBaseURL = URL(string: "\(safariExtensionScheme)://\(host)/") {
            context.baseURL = safariBaseURL
        }

        return context
    }
}

// MARK: - Delegate Functions
/// Choosing Not To Implement:
///
///  - tells our browser to open a new window
///     ```swift
///     func webExtensionController(
///         _ controller: WKWebExtensionController,
///         openNewWindowUsing configuration: WKWebExtension.WindowConfiguration,
///         for extensionContext: WKWebExtensionContext
///     ) async throws -> (any WKWebExtensionWindow)?
///     ```
///
/// - Tells our browser to open options or settings
///     ```swift
///     func webExtensionController(
///         _ controller: WKWebExtensionController,
///         openOptionsPageFor extensionContext: WKWebExtensionContext
///     )
///     ```
extension WebExtensionHost {

    /// tells WebKit which browser windows are currently open and available to an extension.
    func webExtensionController(
        _ controller: WKWebExtensionController,
        openWindowsFor extensionContext: WKWebExtensionContext
    ) -> [any WKWebExtensionWindow] {
        [self]
    }

    func webExtensionController(
        _ controller: WKWebExtensionController,
        focusedWindowFor extensionContext: WKWebExtensionContext
    ) -> (any WKWebExtensionWindow)? {
        self
    }

    /// tells our browser to open a new tab
    func webExtensionController(
        _ controller: WKWebExtensionController,
        openNewTabUsing configuration: WKWebExtension.TabConfiguration,
        for extensionContext: WKWebExtensionContext
    ) async throws -> (any WKWebExtensionTab)? {

        /// Make sure closure and url is present
        guard let url = configuration.url else { return nil }

        /// Call open which returns a ID
        let id = onOpenNewTab(url, configuration.shouldBeActive)
        /// Find the id and return it
        return openTabs.first(where: { $0.id == id})
    }

    /// Handles `browser.runtime.sendNativeMessage`. Extensions load from copied
    /// resource folders, not their app extension bundles, so there is no native
    /// app to forward to and every message fails. Failures are paced per
    /// extension (see `NativeMessageBackoff`) so retry loops cannot spin.
    func webExtensionController(
        _ controller: WKWebExtensionController,
        sendMessage message: Any,
        toApplicationWithIdentifier applicationIdentifier: String?,
        for extensionContext: WKWebExtensionContext
    ) async throws -> Any? {
        let delay = nativeMessageBackoff.delayBeforeFailing(for: extensionContext.uniqueIdentifier, at: .now)
        if delay > .zero {
            try await Task.sleep(for: delay)
        }
        throw NSError(
            domain: "ComfyPortal.WebExtensionHost",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Native messaging is not supported."]
        )
    }

    /// Presents the popover for the Extension
    func webExtensionController(
        _ controller: WKWebExtensionController,
        presentActionPopup action: WKWebExtension.Action,
        for context: WKWebExtensionContext
    ) async throws {
        guard let anchorView = activeWebView else {
            return
        }

        action.popupWebView?.isInspectable = true
        action.popupPopover?.show(
            relativeTo: anchorView.bounds,
            of: anchorView,
            preferredEdge: .maxY
        )
    }
}

@MainActor
private final class WebExtensionTab: NSObject, WKWebExtensionTab {
    let profile: BrowserProfile
    let id: WebViewModel.ID
    weak var webView: WKWebView?

    init(id: WebViewModel.ID, webView: WKWebView, profile: BrowserProfile) {
        self.id = id
        self.webView = webView
        self.profile = profile
    }

    func webView(for context: WKWebExtensionContext) -> WKWebView? { webView }

    /// WebKit only treats a tab as `active` when it belongs to a window whose
    /// `activeTab` is this tab. Without this, `tabs.query({ active: true })` is empty.
    func window(for context: WKWebExtensionContext) -> (any WKWebExtensionWindow)? {
        WebExtensionHostStore.shared.host(for: profile)
    }
}

// MARK: - Native Message Backoff

/// Decides how long to hold back a failing native message, per extension.
///
/// Some extensions retry `sendNativeMessage` as soon as it fails. Bitwarden's
/// vault-timeout check is `for (;;) { await sendMessageToApp("sleep"); ... }`,
/// which spins a full CPU core when every reply fails instantly.
/// The first few failures reply right away so one-off calls can fall back quickly.
/// After that each failure waits longer, doubling from 0.5s up to 10s.
/// An extension that sends nothing for 30s starts fresh.
///
/// Example: an extension retrying in a loop waits 0, 0, 0, 0.5s, 1s, 2s, 4s, 8s, 10s, 10s...
struct NativeMessageBackoff {
    private var recentFailures: [String: (count: Int, lastMessage: ContinuousClock.Instant)] = [:]

    mutating func delayBeforeFailing(for extensionIdentifier: String, at now: ContinuousClock.Instant) -> Duration {
        var count = 1
        if let previous = recentFailures[extensionIdentifier], now - previous.lastMessage < .seconds(30) {
            count = previous.count + 1
        }
        recentFailures[extensionIdentifier] = (count, now)

        guard count > 3 else { return .zero }
        // Capped so the shift cannot overflow on a long-running loop.
        let doublings = min(count - 4, 5)
        return min(.milliseconds(500) * (1 << doublings), .seconds(10))
    }
}
