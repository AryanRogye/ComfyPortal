//
//  WebViewModel.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI
import WebKit
import Combine
import Defaults

final class WebViewModelServices {
    let networkFilteringService: NetworkFilteringService
    let popupFilteringService: PopupFilteringService
    let searchCoordinator: SearchCoordinator

    init(networkFilteringService: NetworkFilteringService, popupFilteringService: PopupFilteringService, searchCoordinator: SearchCoordinator) {
        self.networkFilteringService = networkFilteringService
        self.popupFilteringService = popupFilteringService
        self.searchCoordinator = searchCoordinator
    }
}

/// Owns a WKWebView and publishes navigation state for the UI.
@MainActor
@Observable
final class WebViewModel: Identifiable {

    // MARK: – Public State

    let id: UUID
    let isPrivate: Bool

    let services: WebViewModelServices

    var canGoBack = false
    var canGoForward = false
    var isLoading = false
    var pageTitle: String
    private(set) var currentURL: URL?
    private(set) var faviconURL: URL?
    var estimatedProgress: Double = 0
    var showError = false

    var isCompilingNetworkFiltering: Bool = false
    var appliedNetworkFiltering = false
    var hasAttemptedNetworkFiltering = false
    var networkFilterError: String? = nil
    var networkFilterTask: Task<Void, Never>?

    var appliedPopupBlocking = false
    var popupBlockingError: String? = nil

    var errorMessage: String = ""

    private static let networkFilteringExemptDomains: [String] = [
        "microsoftonline.com",
        "office.com",
        "office365.com",
        "live.com"
    ]

    // MARK: – Settings (read Defaults Framework)

    /// `desktopMode`, `customUserAgent`, `autoRetryEnabled`, and `retryDelay`
    /// are all initially getting their values from the `Defaults` Framework
    /// since the `SettingsView` does not get each `WebViewModel` it sends out:
    /// [desktopModeDidChange](x-source-tag://settingsView_desktopModeDidChange)
    /// [customUserAgentDidChange](x-source-tag://settingsView_customUserAgentDidChange)
    /// [autoRetryEnabledDidChange](x-source-tag://settingsView_autoRetryEnabledDidChange)
    /// [retryDelayDidChange](x-source-tag://settingsView_retryDelayDidChange)
    /// [searchEngineDidChange](x-source-tag://settingsView_searchEngineDidChange)
    public static let desktopModeDidChange = Notification.Name("WebViewModel.desktopModeDidChange")
    public static let customUserAgentDidChange = Notification.Name("WebViewModel.customUserAgentDidChange")
    public static let autoRetryEnabledDidChange = Notification.Name("WebViewModel.autoRetryEnabledDidChange")
    public static let retryDelayDidChange = Notification.Name("WebViewModel.retryDelayDidChange")
    public static let searchEngineDidChange = Notification.Name("WebViewModel.searchEngineDidChange")

    private var desktopModeObserver: NSObjectProtocol?
    private var customUserAgentObserver: NSObjectProtocol?
    private var autoRetryObserver: NSObjectProtocol?
    private var retryDelayObserver: NSObjectProtocol?
    private var searchEngineObserver: NSObjectProtocol?

    var desktopMode: Bool = Defaults[.desktopMode]
    var customUserAgent: String = Defaults[.customUserAgent]
    var autoRetryEnabled: Bool = Defaults[.autoRetryEnabled]
    var retryDelay: Int = Defaults[.retryDelay]
    var searchEngine: SearchEngine = Defaults[.searchEngine]

    // MARK: – Internal

    let webView: WKWebView

    @ObservationIgnored private var observations: Set<AnyCancellable> = []
    @ObservationIgnored private var kvoTokens: [NSKeyValueObservation] = []
    @ObservationIgnored private var retryCount = 0
    @ObservationIgnored private var networkFilterGeneration = 0
    @ObservationIgnored private var networkFilteringShouldBeApplied = true
    @ObservationIgnored private var pendingLoadTask: Task<Void, Never>?
    private(set) var requestedURL: URL?

    private let maxRetries = 3

    private static let privateDataStore = WKWebsiteDataStore.nonPersistent()

    // MARK: – Init

    init(id: UUID = UUID(), pageTitle: String? = nil, isPrivate: Bool = false, services: WebViewModelServices) {
        self.id = id
        self.isPrivate = isPrivate
        self.pageTitle = pageTitle ?? Defaults[.searchEngine].rawValue
        self.services = services

        let config = WKWebViewConfiguration()
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.websiteDataStore = isPrivate ? Self.privateDataStore : .default()

        /// Load Popup Blocking
        do {
            let javascript = try services.popupFilteringService.getJavascript()
            let script = WKUserScript(
                source: javascript,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: false,
                in: .defaultClient
            )
            config.userContentController.addUserScript(script)
            appliedPopupBlocking = true
        } catch {
            self.popupBlockingError = error.localizedDescription
            appliedPopupBlocking = false
        }

        let wv = WKWebView(frame: .zero, configuration: config)
        wv.allowsBackForwardNavigationGestures = true

        // GPU rendering optimizations
        wv.isOpaque = true
        wv.layer.drawsAsynchronously = true
        wv.layer.shouldRasterize = false          // let the GPU composite live
        wv.scrollView.decelerationRate = .normal
#if DEBUG
        wv.isInspectable = true
#endif

        self.webView = wv

        attachNetworkFilters()

        applyUserAgent()
        startObserving()
        observeDesktopMode()
        observeCustomUserAgent()
        observeAutoRetryEnabled()
        observeRetryDelay()
        observeSearchEngine()
    }

    @MainActor
    deinit {
        func remove(_ observer: NSObjectProtocol) {
            NotificationCenter.default.removeObserver(observer)
        }
        if let desktopModeObserver { remove(desktopModeObserver ) }
        if let customUserAgentObserver { remove(customUserAgentObserver) }
        if let autoRetryObserver { remove(autoRetryObserver) }
        if let retryDelayObserver { remove(retryDelayObserver) }
        if let searchEngineObserver { remove(searchEngineObserver) }
    }

    // MARK: – Public API

    func loadHome() {
        retryCount = 0
        showError = false
        load(searchEngine.homeURL)
    }

    /// Records History called by:
    /// [WebView](x-source-tag://WKNavigationDelegate_didFinishNavigation)
    func recordHistory(url: URL, title: String) {
        services.searchCoordinator.recordHistoryVisit(
            url: url,
            title: title,
            isPrivate: isPrivate
        )
    }

    /// Navigates to a URL string or performs a Google search.
    func loadURL(_ input: String) {
        retryCount = 0
        showError = false

        switch services.searchCoordinator.resolve(
            input,
            with: searchEngine
        ) {
        case .empty:
            return

        case .url(let url):
            load(url)

        case .search(_, let url):
            load(url)
        }
    }

    private func load(_ url: URL) {
        pendingLoadTask?.cancel()
        pendingLoadTask = nil
        requestedURL = url
        if isPrivate || MicrosoftSessionStore.shared.isReady {
            updateNetworkFiltering(for: url)
            webView.load(URLRequest(url: url))
            return
        }
        pendingLoadTask = Task { [weak self] in
            await MicrosoftSessionStore.shared.prepareForNavigation()
            guard !Task.isCancelled, let self else { return }
            self.updateNetworkFiltering(for: url)
            self.webView.load(URLRequest(url: url))
            self.pendingLoadTask = nil
        }
    }

    func goBack() { webView.goBack() }
    func goForward() { webView.goForward() }

    func reload() {
        retryCount = 0
        showError = false
        if pendingLoadTask != nil, let requestedURL {
            load(requestedURL)
            return
        }
        webView.reload()
    }

    func stopLoading() {
        pendingLoadTask?.cancel()
        pendingLoadTask = nil
        webView.stopLoading()
    }

    func applyUserAgent() {
        webView.customUserAgent = desktopMode ? customUserAgent : nil
    }

    // MARK: – Retry Logic

    func handleLoadFailure(_ error: Error) {
        let error = error as NSError
        if error.domain == NSURLErrorDomain,
           error.code == NSURLErrorCancelled {
            return
        }

        guard autoRetryEnabled, retryCount < maxRetries else {
            showError = true
            errorMessage = error.localizedDescription
            return
        }
        retryCount += 1
        Task {
            try? await Task.sleep(for: .seconds(retryDelay))
            webView.reload()
        }
    }

    // MARK: – KVO

    private func startObserving() {
        kvoTokens.append(
            webView.observe(\.canGoBack, options: .new) { [weak self] _, change in
                guard let self else { return }
                let val = change.newValue ?? false
                Task { @MainActor in self.canGoBack = val }
            }
        )
        kvoTokens.append(
            webView.observe(\.canGoForward, options: .new) { [weak self] _, change in
                guard let self else { return }
                let val = change.newValue ?? false
                Task { @MainActor in self.canGoForward = val }
            }
        )
        kvoTokens.append(
            webView.observe(\.isLoading, options: .new) { [weak self] _, change in
                guard let self else { return }
                let val = change.newValue ?? false
                Task { @MainActor in self.isLoading = val }
            }
        )
        kvoTokens.append(
            webView.observe(\.title, options: .new) { [weak self] _, change in
                guard let self else { return }
                let raw = change.newValue ?? nil
                let title = (raw?.isEmpty == false) ? raw! : "Hulu"
                Task { @MainActor in self.pageTitle = title }
            }
        )
        startObservingFaviconURL()
        kvoTokens.append(
            webView.observe(\.estimatedProgress, options: .new) { [weak self] _, change in
                guard let self else { return }
                let val = change.newValue ?? 0
                Task { @MainActor in self.estimatedProgress = val }
            }
        )
    }
}

// MARK: - Observation
extension WebViewModel {
    public func observeDesktopMode() {
        desktopModeObserver = NotificationCenter.default.addObserver(
            forName: Self.desktopModeDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.desktopMode = Defaults[.desktopMode]
                self.applyUserAgent()
                self.reload()
            }
        }
    }
    public func observeCustomUserAgent() {
        customUserAgentObserver = NotificationCenter.default.addObserver(
            forName: Self.customUserAgentDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.customUserAgent = Defaults[.customUserAgent]
                self.applyUserAgent()
                self.reload()
            }
        }
    }
    public func observeAutoRetryEnabled() {
        autoRetryObserver = NotificationCenter.default.addObserver(
            forName: Self.autoRetryEnabledDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.autoRetryEnabled = Defaults[.autoRetryEnabled]
            }
        }
    }
    public func observeRetryDelay() {
        retryDelayObserver = NotificationCenter.default.addObserver(
            forName: Self.retryDelayDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.retryDelay = Defaults[.retryDelay]
            }
        }
    }
    public func observeSearchEngine() {
        searchEngineObserver = NotificationCenter.default.addObserver(
            forName: Self.searchEngineDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.searchEngine = Defaults[.searchEngine]
            }
        }
    }
}

// MARK: - Network Filtering
extension WebViewModel {
    func retryNetworkFilters() {
        networkFilterError = nil
        hasAttemptedNetworkFiltering = false
        attachNetworkFilters()
    }

    /// Function Checks if we should apply network filtering rules to the URL or not
    /// Keeps filtering in sync with the next main-frame destination.
    func updateNetworkFiltering(for url: URL?) {
        guard let url else { return }

        let shouldApply = shouldApplyNetworkFiltering(to: url)
        networkFilteringShouldBeApplied = shouldApply

        if shouldApply {
            print("Applying Network Filters")
            attachNetworkFilters()
        } else {
            print("Removing Network Filters")
            removeNetworkFilters()
        }
    }

    /// Removes Network Filters for the webview
    private func removeNetworkFilters() {
        networkFilteringShouldBeApplied = false

        /// Invalidate any older attachment task so it cannot add the filters
        /// after navigation has entered an exempt website.
        networkFilterGeneration += 1

        /// Cancel if we're attaching
        networkFilterTask?.cancel()
        networkFilterTask = nil
        isCompilingNetworkFiltering = false
        hasAttemptedNetworkFiltering = false
        networkFilterError = nil

        /// Check Cache First
        if let cachedRuleList = services.networkFilteringService.ruleList {
            webView.configuration.userContentController.remove(cachedRuleList)
        }
        appliedNetworkFiltering = false
    }

    /// Function Attaches Network Filtering Rules to the webview
    private func attachNetworkFilters() {
        networkFilteringShouldBeApplied = true

        if appliedNetworkFiltering || hasAttemptedNetworkFiltering {
            return
        }

        /// Check Cache first
        if let cachedRuleList = services.networkFilteringService.ruleList {
            self.webView.configuration.userContentController.add(cachedRuleList)
            appliedNetworkFiltering = true
            hasAttemptedNetworkFiltering = true
            networkFilterError = nil
            return
        }

        isCompilingNetworkFiltering = true
        networkFilterError = nil

        networkFilterGeneration += 1
        let generation = networkFilterGeneration

        /// Cancel an older attachment attempt before starting a new one.
        networkFilterTask?.cancel()
        networkFilterTask = Task {
            defer {
                if generation == self.networkFilterGeneration {
                    self.isCompilingNetworkFiltering = false
                    self.networkFilterTask = nil
                }
            }
            do {
                let ruleList = try await services.networkFilteringService.compileNetworkRules()
                try Task.checkCancellation()
                guard generation == networkFilterGeneration,
                      networkFilteringShouldBeApplied else { return }

                webView.configuration.userContentController.add(ruleList)
                appliedNetworkFiltering = true
                hasAttemptedNetworkFiltering = true
            } catch is CancellationError {
                /// Ignore
                return
            } catch {
                guard generation == networkFilterGeneration else { return }

                /// Ignore Error
                /// we dont want to block the users flow
                networkFilterError = error.localizedDescription
                hasAttemptedNetworkFiltering = true
            }
        }
    }

    /// Function checks the url against a list of websites that we dont want network filtering on
    /// returns true if we should apply network filtering rules
    /// returns false if we shouldnt apply network filtering rules
    private func shouldApplyNetworkFiltering(to url: URL) -> Bool {
        guard let host = url.host?.lowercased() else {
            return true
        }

        return !Self.networkFilteringExemptDomains.contains { domain in
            host == domain || host.hasSuffix(".\(domain)")
        }
    }
}

// MARK: - Favicon
extension WebViewModel {

    func refreshFaviconURL() {
        let pageURL = webView.url
        let script = """
            (() => {
                const links = Array.from(document.querySelectorAll(
                    'link[rel~="icon"], link[rel="apple-touch-icon"], link[rel="apple-touch-icon-precomposed"]'
                ));

                const candidates = links.map(link => {
                    const sizes = (link.getAttribute('sizes') || '')
                        .split(/\\s+/)
                        .map(size => Number(size.split('x')[0]))
                        .filter(Number.isFinite);
                    return {
                        href: link.href,
                        size: sizes.length ? Math.max(...sizes) : 0
                    };
                });

                candidates.sort((lhs, rhs) => rhs.size - lhs.size);
                return candidates[0]?.href || null;
            })();
            """

        webView.evaluateJavaScript(script) { [weak self] result, _ in
            guard let self else { return }

            Task { @MainActor in
                guard self.webView.url == pageURL else { return }

                if let value = result as? String,
                   let discoveredURL = URL(string: value) {
                    self.faviconURL = discoveredURL
                } else {
                    self.faviconURL = pageURL.flatMap(Self.defaultFaviconURL(for:))
                }
            }
        }
    }

    private func startObservingFaviconURL() {
        kvoTokens.append(
            webView.observe(\.url, options: [.initial, .new]) { [weak self] _, change in
                guard let self else { return }
                let url = change.newValue ?? nil

                Task { @MainActor in
                    if Self.originIdentifier(for: self.currentURL)
                        != Self.originIdentifier(for: url) {
                        self.faviconURL = nil
                    }
                    self.currentURL = url
                }
            }
        )
    }

    private static func defaultFaviconURL(for pageURL: URL) -> URL? {
        guard let scheme = pageURL.scheme, let host = pageURL.host else { return nil }

        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.port = pageURL.port
        components.path = "/favicon.ico"
        return components.url
    }

    private static func originIdentifier(for url: URL?) -> String? {
        guard let url, let scheme = url.scheme, let host = url.host else { return nil }
        return "\(scheme.lowercased())://\(host.lowercased()):\(url.port ?? 0)"
    }
}
