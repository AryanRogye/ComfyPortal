//
//  WebViewModelServices.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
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

    var showAISidebar: Bool = false
    var canGoBack = false
    var canGoForward = false
    var isLoading = false
    var pageTitle: String
    private(set) var currentURL: URL?
    private(set) var faviconURL: URL?
    var estimatedProgress: Double = 0
    var showError = false

    private(set) var debugTextCall: String?

    var isCompilingNetworkFiltering: Bool = false
    var appliedNetworkFiltering = false
    var hasAttemptedNetworkFiltering = false
    var networkFilterError: String? = nil
    var networkFilterTask: Task<Void, Never>?
    private var networkFilterGeneration = 0

    var appliedPopupBlocking = false
    var popupBlockingError: String? = nil
    private var popupBlockingScript: WKUserScript?

    var errorMessage: String = ""

    var dominantColorInPage: NSColor?
    var iconColor: Color?

    var search: String = ""
    var isSearchFocused: Bool = false

    var isWebViewFocused: Bool = false

    // MARK: – Settings (read Defaults Framework)

    /// `desktopMode`, `customUserAgent`, `autoRetryEnabled`, and `retryDelay`
    /// are all initially getting their values from the `Defaults` Framework
    /// since the `SettingsView` does not get each `WebViewModel` it sends out:
    /// [desktopModeDidChange](x-source-tag://settingsView_desktopModeDidChange_ns)
    /// [customUserAgentDidChange](x-source-tag://settingsView_customUserAgentDidChange_ns)
    /// [autoRetryEnabledDidChange](x-source-tag://settingsView_autoRetryEnabledDidChange_ns)
    /// [retryDelayDidChange](x-source-tag://settingsView_retryDelayDidChange_ns)
    /// [searchEngineDidChange](x-source-tag://settingsView_searchEngineDidChange_ns)
    public static let desktopModeDidChange = Notification.Name("WebViewModel.desktopModeDidChange")
    public static let customUserAgentDidChange = Notification.Name("WebViewModel.customUserAgentDidChange")
    public static let autoRetryEnabledDidChange = Notification.Name("WebViewModel.autoRetryEnabledDidChange")
    public static let retryDelayDidChange = Notification.Name("WebViewModel.retryDelayDidChange")
    public static let searchEngineDidChange = Notification.Name("WebViewModel.searchEngineDidChange")
    public static let enableNetworkBlockingDidChange = Notification.Name("WebViewModel.enableNetworkBlockingDidChange")
    public static let enablePopupBlockingDidChange = Notification.Name("WebViewModel.enablePopupBlockingDidChange")
    public static let blockingAdsDidChange = Notification.Name("WebViewModel.blockingAdsDidChange")
    public static let enableProxyDidChange = Notification.Name("WebViewModel.enableProxyDidChange")
    public static let proxyConfigDidChange = Notification.Name("WebViewModel.proxyConfigDidChange")

    private var desktopModeObserver: NSObjectProtocol?
    private var customUserAgentObserver: NSObjectProtocol?
    private var autoRetryObserver: NSObjectProtocol?
    private var retryDelayObserver: NSObjectProtocol?
    private var searchEngineObserver: NSObjectProtocol?
    private var enableNetworkBlockingObserver: NSObjectProtocol?
    private var enablePopupBlockingObserver: NSObjectProtocol?
    private var blockingAdsObserver: NSObjectProtocol?
    private var enableProxyObserver: NSObjectProtocol?
    private var proxyConfigObserver: NSObjectProtocol?

    var desktopMode: Bool = Defaults[.desktopMode]
    var customUserAgent: String = Defaults[.customUserAgent]
    var autoRetryEnabled: Bool = Defaults[.autoRetryEnabled]
    var retryDelay: Int = Defaults[.retryDelay]
    var searchEngine: SearchEngine = Defaults[.searchEngine]

    var enableNetworkBlocking: Bool = Defaults[.enableNetworkBlocking]
    var enablePopupBlocking: Bool = Defaults[.enablePopupBlocking]
    var blockingAds: Bool = Defaults[.blockingAds]
    var enableProxy: Bool = Defaults[.enableProxy]
    var proxyConfig: ProxyConfig? = Defaults[.proxyConfig]

    // MARK: – Internal

    let webView: WebViewContainer
    @ObservationIgnored let popupPresenter = WebPopupPresenter()
    var pid: pid_t?

    @ObservationIgnored private var observations: Set<AnyCancellable> = []
    @ObservationIgnored private var kvoTokens: [NSKeyValueObservation] = []
    @ObservationIgnored private var retryCount = 0
    @ObservationIgnored private var pendingLoadTask: Task<Void, Never>?

    private(set) var requestedURL: URL?

    private let maxRetries = 3

    private static let privateDataStore = WKWebsiteDataStore.nonPersistent()

    private var perfMonitor: Task<Void, Never>?

    private(set) var memory: Double?
    private(set) var threadCount: Int?
    private(set) var cpu: Double?
    private(set) var isFrozen = false

    // MARK: – Init

    public static func setTrackingPreventionEnabled(_ value: Bool) {
        WKWebsiteDataStore.setTrackingPreventionEnabled(value)
    }

    init(id: UUID = UUID(), pageTitle: String? = nil, isPrivate: Bool = false, services: WebViewModelServices) {
        self.id = id
        self.isPrivate = isPrivate
        self.pageTitle = pageTitle ?? Defaults[.searchEngine].rawValue
        self.services = services

        let config = WKWebViewConfiguration()
        if Defaults[.blockingAds] {
            UBOLWebExtensionSpikeHost.shared.configure(config)
        }
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.preferences.isElementFullscreenEnabled = true
        config.mediaTypesRequiringUserActionForPlayback = []

        config.websiteDataStore = isPrivate ? Self.privateDataStore : WKWebsiteDataStore.default()

        Self.applyProxySettings(to: config.websiteDataStore)

        /// Load Popup Blocking
        if Defaults[.enablePopupBlocking] {
            do {
                let javascript = try services.popupFilteringService.getJavascript()
                let script = WKUserScript(
                    source: javascript,
                    injectionTime: .atDocumentEnd,
                    forMainFrameOnly: false,
                    in: .defaultClient
                )
                config.userContentController.addUserScript(script)
                popupBlockingScript = script
                appliedPopupBlocking = true
            } catch {
                self.popupBlockingError = error.localizedDescription
                appliedPopupBlocking = false
            }
        }

        let wv = WebViewContainer(frame: .zero, configuration: config)
        wv.allowsBackForwardNavigationGestures = true

        // GPU rendering optimizations
        wv.layer?.isOpaque = true
        wv.layer?.drawsAsynchronously = true
        wv.layer?.shouldRasterize = false          // let the GPU composite live
//        wv.scrollView.decelerationRate = .normal
#if DEBUG
        wv.isInspectable = true
#endif

        self.webView = wv
        if Defaults[.blockingAds] {
            UBOLWebExtensionSpikeHost.shared.register(wv)
        }

        if !ProcessInfo.isSwiftUIPreview {
            attachNetworkFilters()
            attachOutlookScripts()
            attachFillFocusedFieldScript()
        }

        applyUserAgent()
        startObserving()

        if !ProcessInfo.isSwiftUIPreview {
            observeProxyConfig()
            observeEnableProxy()
            observeBlockingAds()
            observeEnableNetworkBlocking()
            observeEnablePopupBlocking()
            observeDesktopMode()
            observeCustomUserAgent()
            observeAutoRetryEnabled()
            observeRetryDelay()
            observeSearchEngine()
        }
    }

    @MainActor
    deinit {
        func remove(_ observer: NSObjectProtocol) {
            NotificationCenter.default.removeObserver(observer)
        }
        if let enableProxyObserver { remove(enableProxyObserver) }
        if let proxyConfigObserver { remove(proxyConfigObserver) }
        if let enablePopupBlockingObserver { remove(enablePopupBlockingObserver) }
        if let blockingAdsObserver { remove(blockingAdsObserver) }
        if let enableNetworkBlockingObserver { remove(enableNetworkBlockingObserver) }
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
    /// [WebView](x-source-tag://WKNavigationDelegate_didFinishNavigation_ns)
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

    public func loadURL(_ url: URL) {
        retryCount = 0
        showError = false
        load(url)
    }

    /// this is required because apple requires openUrl to work
    private func load(_ url: URL) {
        pendingLoadTask?.cancel()
        pendingLoadTask = nil
        requestedURL = url
        if isPrivate || MicrosoftSessionStore.shared.isReady {
            webView.load(URLRequest(url: url))
            return
        }
        pendingLoadTask = Task { [weak self] in
            await MicrosoftSessionStore.shared.prepareForNavigation()
            guard !Task.isCancelled, let self else { return }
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
}

// MARK: - Appearance
extension WebViewModel {
    public func loadPageColor() {
        self.webView.takeSnapshot(with: nil) { image, error in
            if let error {
                print("Error Taking Snapshot: \(error.localizedDescription)")
                return
            }
            if let image {
                self.dominantColorInPage = WebViewColorExtractor.getDominantColor(from: image)
                guard let dominantColorInPage = self.dominantColorInPage else { return }
                if dominantColorInPage.isDark() {
                    self.iconColor = .white.opacity(0.8)
                } else {
                    self.iconColor = .black.opacity(0.8)
                }
            }
        }
    }
}

// MARK: – KVO
extension WebViewModel {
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
                // WebKit can clear the title while a navigation is in flight.
                // Preserve this tab's last title until a new one is available.
                guard let title = change.newValue ?? nil,
                      !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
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

    public static func postEnableProxyServer() {
        NotificationCenter.default.post(
            name: WebViewModel.enableProxyDidChange,
            object: self
        )
    }

    public func observeProxyConfig() {
        proxyConfigObserver = NotificationCenter.default.addObserver(
            forName: Self.proxyConfigDidChange,
            object: nil,
            queue: .main)
        { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.proxyConfig = Defaults[.proxyConfig]
                self.applyProxySettings()
            }
        }
    }

    public func observeEnableProxy() {
        enableProxyObserver = NotificationCenter.default.addObserver(
            forName: Self.enableProxyDidChange,
            object: nil,
            queue: .main)
        { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.enableProxy = Defaults[.enableProxy]
                self.applyProxySettings()
            }
        }
    }

    public func observeBlockingAds() {
        blockingAdsObserver = NotificationCenter.default.addObserver(
            forName: Self.blockingAdsDidChange,
            object: nil,
            queue: .main)
        { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.blockingAds = Defaults[.blockingAds]
            }
        }
    }

    public func observeEnableNetworkBlocking() {
        enableNetworkBlockingObserver = NotificationCenter.default.addObserver(
            forName: Self.enableNetworkBlockingDidChange,
            object: nil,
            queue: .main)
        { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.enableNetworkBlocking = Defaults[.enableNetworkBlocking]
                if self.enableNetworkBlocking {
                    self.attachNetworkFilters()
                } else {
                    self.detachNetworkFilters()
                }
            }
        }
    }

    public func observeEnablePopupBlocking() {
        enablePopupBlockingObserver = NotificationCenter.default.addObserver(
            forName: Self.enablePopupBlockingDidChange,
            object: nil,
            queue: .main)
        { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.enablePopupBlocking = Defaults[.enablePopupBlocking]
                if self.enablePopupBlocking {
                    self.attachPopupBlocking(to: self.webView.configuration)
                } else {
                    self.detachPopupBlocking()
                }
            }
        }
    }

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

// MARK: - Proxy Related
extension WebViewModel {
    private static func applyProxySettings(to dataStore: WKWebsiteDataStore) {
        guard Defaults[.enableProxy],
              let config = Defaults[.proxyConfig], config.isValid,
              let portNumber = UInt16(config.port),
              let port = NWEndpoint.Port(rawValue: portNumber) else {
            dataStore.proxyConfigurations = []
            return
        }

        let host = NWEndpoint.Host(config.ip.trimmingCharacters(in: .whitespacesAndNewlines))
        dataStore.proxyConfigurations = [
            ProxyConfiguration(socksv5Proxy: .hostPort(host: host, port: port))
        ]
    }

    private func applyProxySettings() {
        Self.applyProxySettings(to: webView.configuration.websiteDataStore)
    }
}

// MARK: - Popup Blocking
extension WebViewModel {
    private func attachPopupBlocking(to configuration: WKWebViewConfiguration) {
        guard popupBlockingScript == nil else { return }
        /// Load Popup Blocking
        do {
            let javascript = try services.popupFilteringService.getJavascript()
            let script = WKUserScript(
                source: javascript,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: false,
                in: .defaultClient
            )
            configuration.userContentController.addUserScript(script)
            popupBlockingScript = script
            appliedPopupBlocking = true
            popupBlockingError = nil
        } catch {
            self.popupBlockingError = error.localizedDescription
            appliedPopupBlocking = false
        }
    }

    private func detachPopupBlocking() {
        guard let popupBlockingScript else { return }
        webView.configuration.userContentController.removeUserScript(popupBlockingScript)
        self.popupBlockingScript = nil
        appliedPopupBlocking = false
    }
}

// MARK: - Extensions
extension WebViewModel {
    public func activateExtension() {
        guard blockingAds else { return }
        UBOLWebExtensionSpikeHost.shared.activate(webView)
    }
    public func closeExtension() {
        guard blockingAds else { return }
        UBOLWebExtensionSpikeHost.shared.close(webView)
    }
}

// MARK: - Network Filtering
extension WebViewModel {
    func retryNetworkFilters() {
        networkFilterError = nil
        hasAttemptedNetworkFiltering = false
        attachNetworkFilters()
    }

    private func detachNetworkFilters() {
        networkFilterGeneration += 1
        networkFilterTask?.cancel()
        networkFilterTask = nil
        isCompilingNetworkFiltering = false
        appliedNetworkFiltering = false
        hasAttemptedNetworkFiltering = false

        if let ruleList = services.networkFilteringService.ruleList {
            webView.configuration.userContentController.remove(ruleList)
        }
    }

    // Function Attaches Network Filtering Rules to the webview
    private func attachNetworkFilters() {
        guard enableNetworkBlocking else { return }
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

        /// Cancel an older attachment attempt before starting a new one.
        networkFilterTask?.cancel()
        networkFilterGeneration += 1
        let generation = networkFilterGeneration
        networkFilterTask = Task {
            defer {
                if self.networkFilterGeneration == generation {
                    self.isCompilingNetworkFiltering = false
                    self.networkFilterTask = nil
                }
            }
            do {
                let ruleList = try await services.networkFilteringService.compileNetworkRules()
                try Task.checkCancellation()
                guard networkFilterGeneration == generation, enableNetworkBlocking else { return }
                webView.configuration.userContentController.add(ruleList)
                appliedNetworkFiltering = true
                hasAttemptedNetworkFiltering = true
            } catch is CancellationError {
                /// Ignore
                return
            } catch {
                guard networkFilterGeneration == generation, enableNetworkBlocking else { return }
                /// Ignore Error
                /// we dont want to block the users flow
                networkFilterError = error.localizedDescription
                hasAttemptedNetworkFiltering = true
            }
        }
    }
}

// MARK: - Scripts
extension WebViewModel {

    public func attachFillFocusedFieldScript() {
        guard let url = Bundle.main.url(
            forResource: "fillFocusedField",
            withExtension: "js"
        ) else {
            fatalError("Missing fillFocusedField.js")
        }

        if let js = try? String(contentsOf: url, encoding: .utf8) {
            webView.evaluateJavaScript(js)
        }
    }

    public func attachOutlookScripts() {
        guard let url = Bundle.main.url(
            forResource: "outlook-notification",
            withExtension: "js"
        ) else {
            fatalError("Missing outlook.js")
        }

        if let outlookJS = try? String(contentsOf: url, encoding: .utf8) {
            webView.evaluateJavaScript(outlookJS)
        }
    }

}

// MARK: - DEBUG
extension WebViewModel {
    public func debugText() {
        print("BEFORE")

        webView._debugTextVisibleText { str in
            print("CALLBACK")
            print("Debug Text:", str)
            self.debugTextCall = str
        }

        print("AFTER")
    }
}

// MARK: - Playback
extension WebViewModel {
    public func getNowPlayingInfo() {
        webView._requestActiveNowPlayingSessionInfo {
            allowsControlsVisibility,
            registeredAsNowPlayingApp,
            isPlaying,
            title,
            artwork,
            rate,
            duration,
            currentTime,
            uniqueIdentifier,
            updateTime in

            print("controls:", allowsControlsVisibility)
            print("registered:", registeredAsNowPlayingApp)
            print("isPlaying:", isPlaying)
            print("title:", title)
            print("artwork", artwork)
            print("duration:", duration)
            print("currentTime:", currentTime)
            print("id:", uniqueIdentifier)
            print("updateTime:", updateTime)
        }
    }
}

// MARK: - Process
extension WebViewModel {
    public func toggleSuspend() {
        guard let pid, pid > 0 else { return }

        let result = isFrozen
        ? resume_process(pid)
        : freeze_process(pid)

        guard result == 0 else {
            perror("toggleSuspend")
            return
        }

        isFrozen.toggle()
    }

    public func loadPID() {
        self.pid = WebKitProcessLocator.webProcessIdentifier(for: webView)
        beginMonitoringPID()
    }

    private func beginMonitoringPID() {
        perfMonitor?.cancel()

        var lastCPUTime: UInt64 = 0
        var lastPidChecked: pid_t? = nil

        perfMonitor = Task.detached(priority: .background) { [weak self] in

            func getMemory(for pid: pid_t) -> Double {
                let mem = getMemoryForProcess(pid)
                let gb = Double(mem) / 1_000_000_000
                return gb
            }

            func getCPUUsage(for pid: pid_t) -> (Int32, Double) {

                if lastPidChecked != pid {
                    lastPidChecked = pid
                    lastCPUTime = 0
                }

                var processThreadInfo: ProcessThreadInfo = .init()
                let result = getCPUInfo(pid, &processThreadInfo)
                if result == -1 {
                    return (0, 0)
                }

                let cpuTime = processThreadInfo.cpuTime

                guard cpuTime >= lastCPUTime else {
                    lastCPUTime = cpuTime
                    return (processThreadInfo.count, 0.0)
                }

                if lastCPUTime != 0 {
                    let delta = cpuTime - lastCPUTime
                    let cpuSeconds = Double(delta) / 1_000_000_000
                    let cpuPercent = (cpuSeconds / 5.0) * 100.0
                    lastCPUTime = cpuTime
                    return (processThreadInfo.count, cpuPercent)
                }

                lastCPUTime = cpuTime
                return (processThreadInfo.count, 0);
            }

            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard let self else { return }
                guard let pid = await pid else { continue }

                let mem = getMemory(for: pid)
                let (threadCount, cpu) = getCPUUsage(for: pid)

                await MainActor.run { [weak self] in
                    guard let self else { return }
                    self.memory = mem
                    self.threadCount = Int(threadCount)
                    self.cpu = cpu
                }
            }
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
