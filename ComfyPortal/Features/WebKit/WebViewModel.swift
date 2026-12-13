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
    /// Current Favicon icon `URL`
    private(set) var faviconURL: URL?
    private(set) var lightFaviconURL: URL?
    private(set) var darkFaviconURL: URL?

    var estimatedProgress: Double = 0
    var showError = false

    /// Flag to know if find on page is shown or not
    private(set) var isFindOnPageShown: Bool = false

    private(set) var findFocusRequestID = 0

    private(set) var networkingState = WebViewNetworkFilteringState()
    private(set) var popupBlockingState = PopupBlockingState()

    /// This is applied when we load a page, we can take a snapshot and extract the most dominant color
    /// in page
    private(set) var dominantColorInPage: UIColor?

    /// Icon Color is applied based on the shade of the `dominantColorInPage`
    private(set) var iconColor: Color?

    /// when icon color is requested we use this to handle color requests in order
    private var colorTaskQueue = TaskQueue()

    @Observable
    @MainActor
    final class WebViewNetworkFilteringState {
        fileprivate(set) var isCompilingNetworkFiltering = false
        fileprivate(set) var appliedNetworkFiltering = false
        fileprivate(set) var hasAttemptedNetworkFiltering = false
        fileprivate(set) var networkFilterError: String?

        @ObservationIgnored
        fileprivate var networkFilterTask: Task<Void, Never>?

        @ObservationIgnored
        fileprivate var networkFilterGeneration = 0
    }

    @Observable
    @MainActor
    final class PopupBlockingState {
        fileprivate(set) var appliedPopupBlocking = false
        fileprivate(set) var popupBlockingError: String?

        fileprivate var popupBlockingScript: WKUserScript?
    }

    var errorMessage: String = ""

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
    static let enableNetworkBlockingDidChange = Notification.Name("WebViewModel.enableNetworkBlockingDidChange")
    static let enablePopupBlockingDidChange = Notification.Name("WebViewModel.enablePopupBlockingDidChange")


    private var desktopModeObserver: NSObjectProtocol?
    private var customUserAgentObserver: NSObjectProtocol?
    private var autoRetryObserver: NSObjectProtocol?
    private var retryDelayObserver: NSObjectProtocol?
    private var searchEngineObserver: NSObjectProtocol?
    private var enableNetworkBlockingObserver: NSObjectProtocol?
    private var enablePopupBlockingObserver: NSObjectProtocol?

    var desktopMode: Bool = Defaults[.desktopMode]
    var customUserAgent: String = Defaults[.customUserAgent]
    var autoRetryEnabled: Bool = Defaults[.autoRetryEnabled]
    var retryDelay: Int = Defaults[.retryDelay]
    var searchEngine: SearchEngine = Defaults[.searchEngine]
    var enableNetworkBlocking: Bool = Defaults[.enableNetworkBlocking]
    var enablePopupBlocking = Defaults[.enablePopupBlocking]

    // MARK: – Internal

    let webView: WKWebView

    @ObservationIgnored private var observations: Set<AnyCancellable> = []
    @ObservationIgnored private var kvoTokens: [NSKeyValueObservation] = []
    /// Retry Task so we can load up a max of `maxRetries`
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    @ObservationIgnored private var retryCount = 0
    @ObservationIgnored private var pendingLoadTask: Task<Void, Never>?
    private(set) var requestedURL: URL?

    private let maxRetries = 3

    private static let privateDataStore = WKWebsiteDataStore.nonPersistent()

    public var lastImage: UIImage?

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

        Self.attachScripts(to: config.userContentController)

        /// Load Popup Blocking
        var popupBlockingScript: WKUserScript?
        var popupBlockingError: String?
        var appliedPopupBlocking = false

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
                popupBlockingError = error.localizedDescription
            }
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
        self.popupBlockingState.appliedPopupBlocking = appliedPopupBlocking
        self.popupBlockingState.popupBlockingError = popupBlockingError
        self.popupBlockingState.popupBlockingScript = popupBlockingScript

        attachNetworkFilters()

        applyUserAgent()
        startObserving()
        observeDesktopMode()
        observeCustomUserAgent()
        observeAutoRetryEnabled()
        observeRetryDelay()
        observeEnableNetworkBlocking()
        observeEnablePopupBlocking()
        observeSearchEngine()
    }

    @MainActor
    deinit {
        func remove(_ observer: NSObjectProtocol) {
            NotificationCenter.default.removeObserver(observer)
        }
        clearKVOTokens()
        retryTask?.cancel()
        pendingLoadTask?.cancel()
        networkingState.networkFilterTask?.cancel()

        if let desktopModeObserver { remove(desktopModeObserver ) }
        if let customUserAgentObserver { remove(customUserAgentObserver) }
        if let autoRetryObserver { remove(autoRetryObserver) }
        if let retryDelayObserver { remove(retryDelayObserver) }
        if let searchEngineObserver { remove(searchEngineObserver) }
        if let enableNetworkBlockingObserver { remove(enableNetworkBlockingObserver) }
        if let enablePopupBlockingObserver { remove(enablePopupBlockingObserver) }

        print("DEINIT WebViewModel: \(id)")
    }

    public func clearKVOTokens() {
        kvoTokens.removeAll()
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

    public func loadScreenshot() {
        Task {
            lastImage = try? await self.webView.takeSnapshot(configuration: .none)
        }
    }

    public func getScreenshot() async -> UIImage? {
        try? await self.webView.takeSnapshot(configuration: .none)
    }

    /// Waits until the web view has drawn a frame on screen.
    /// After a tab switch the web view is put back on screen and is blank for a moment,
    /// so the tab switcher keeps a snapshot on top until this returns.
    ///
    /// Two `requestAnimationFrame`s = the page has drawn at least one full frame.
    /// The `setTimeout` makes sure this never waits longer than 1.5s.
    public func waitUntilWebViewHasDrawn() async {
        _ = try? await webView.callAsyncJavaScript(
            """
            await Promise.race([
                new Promise(done => requestAnimationFrame(() => requestAnimationFrame(done))),
                new Promise(done => setTimeout(done, 1500))
            ])
            """,
            contentWorld: .defaultClient
        )
    }

    private func load(_ url: URL) {
        retryTask?.cancel(); retryTask = nil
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

    func goBack() {
        retryTask?.cancel(); retryTask = nil
        webView.goBack()
    }
    func goForward() {
        retryTask?.cancel(); retryTask = nil
        webView.goForward()
    }

    func reload() {
        retryTask?.cancel(); retryTask = nil
        retryCount = 0
        showError = false
        if pendingLoadTask != nil, let requestedURL {
            load(requestedURL)
            return
        }
        webView.reload()
    }

    func stopLoading() {
        retryTask?.cancel(); retryTask = nil
        pendingLoadTask?.cancel()
        pendingLoadTask = nil
        webView.stopLoading()
    }

    func applyUserAgent() {
        webView.customUserAgent = desktopMode ? customUserAgent : nil
    }

    public func clearError() {
        self.showError = false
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
        retryTask?.cancel()
        retryTask = Task { [weak self, retryDelay] in
            do {
                try await Task.sleep(for: .seconds(retryDelay))
            } catch {
                return
            }

            guard !Task.isCancelled, let self else { return }

            self.retryTask = nil
            self.webView.reload()
        }
    }
}

// MARK: - Appearance
extension WebViewModel {
    private func loadPageColor() {
        colorTaskQueue.enqueue {
            do {
                let result = try await self.webView.evaluateJavaScript(
                    "window.comfyExtractBackgroundColor()"
                )

                guard let dict = result as? [String: Any],
                      let r = dict["r"] as? Double,
                      let g = dict["g"] as? Double,
                      let b = dict["b"] as? Double else {
                    return
                }

                let a = (dict["a"] as? Double) ?? 1.0

                let color = UIColor(
                    red: CGFloat(r / 255.0),
                    green: CGFloat(g / 255.0),
                    blue: CGFloat(b / 255.0),
                    alpha: CGFloat(a)
                )

                self.dominantColorInPage = color
                if color.isDark() {
                    self.iconColor = .white.opacity(0.8)
                } else {
                    self.iconColor = .black.opacity(0.8)
                }
            } catch {
                // Silently handle if script hasn't loaded or page failed
            }
        }
        //        window.comfyExtractBackgroundColor
        //        self.webView?.takeSnapshot(with: nil) { image, error in
        //            if error != nil {
        //                /// silent error
        //                return
        //            }
        //            if let image {
        //                self.snapshot = image
        //                self.dominantColorInPage = WebViewColorExtractor.getDominantColor(from: image)
        //                guard let dominantColorInPage = self.dominantColorInPage else { return }
        //                if dominantColorInPage.isDark() {
        //                    self.iconColor = .white.opacity(0.8)
        //                } else {
        //                    self.iconColor = .black.opacity(0.8)
        //                }
        //            }
        //        }
    }
}

// MARK: - KVO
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
            webView.observe(
                \.underPageBackgroundColor,
                 options: [.initial, .new]
            ) { [weak self] _, _ in
                guard let self else { return }
                Task { @MainActor in
                    self.dominantColorInPage = self.webView.underPageBackgroundColor
                }
            }
        )
        kvoTokens.append(
            webView.observe(\.isLoading, options: .new) { [weak self] _, change in
                guard let self else { return }
                let val = change.newValue ?? false
                Task { @MainActor in
//                    self.loadPageColor()
                    self.isLoading = val
                    if !val {
                        self.loadScreenshot()
                    }
                }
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
    func observeEnableNetworkBlocking() {
        enableNetworkBlockingObserver = NotificationCenter.default.addObserver(
            forName: Self.enableNetworkBlockingDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }

                self.enableNetworkBlocking = Defaults[.enableNetworkBlocking]

                if self.enableNetworkBlocking {
                    self.attachNetworkFilters()
                } else {
                    self.detachNetworkFilters()
                }

                self.reload()
            }
        }
    }

    func observeEnablePopupBlocking() {
        enablePopupBlockingObserver = NotificationCenter.default.addObserver(
            forName: Self.enablePopupBlockingDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }

                self.enablePopupBlocking = Defaults[.enablePopupBlocking]

                if self.enablePopupBlocking {
                    self.attachPopupBlocking(to: self.webView.configuration)
                } else {
                    self.detachPopupBlocking()
                }

                self.reload()
            }
        }
    }
}

// MARK: - Network Filtering
extension WebViewModel {
    func retryNetworkFilters() {
        self.networkingState.networkFilterError = nil
        self.networkingState.hasAttemptedNetworkFiltering = false
        attachNetworkFilters()
    }

    private func detachNetworkFilters() {
        networkingState.networkFilterGeneration += 1
        networkingState.networkFilterTask?.cancel()
        networkingState.networkFilterTask = nil
        networkingState.isCompilingNetworkFiltering = false
        networkingState.appliedNetworkFiltering = false
        networkingState.hasAttemptedNetworkFiltering = false

        if let ruleList = services.networkFilteringService.ruleList {
            webView.configuration.userContentController.remove(ruleList)
        }
    }

    /// Function Attaches Network Filtering Rules to the webview
    private func attachNetworkFilters() {
        guard enableNetworkBlocking else { return }
        if networkingState.appliedNetworkFiltering || networkingState.hasAttemptedNetworkFiltering {
            return
        }

        /// Check Cache first
        if let cachedRuleList = services.networkFilteringService.ruleList {
            self.webView.configuration.userContentController.add(cachedRuleList)
            networkingState.appliedNetworkFiltering = true
            networkingState.hasAttemptedNetworkFiltering = true
            networkingState.networkFilterError = nil
            return
        }

        networkingState.isCompilingNetworkFiltering = true
        networkingState.networkFilterError = nil

        /// Cancel an older attachment attempt before starting a new one.
        networkingState.networkFilterTask?.cancel()
        networkingState.networkFilterGeneration += 1
        let generation = networkingState.networkFilterGeneration
        networkingState.networkFilterTask = Task {
            defer {
                if self.networkingState.networkFilterGeneration == generation {
                    self.networkingState.isCompilingNetworkFiltering = false
                    self.networkingState.networkFilterTask = nil
                }
            }
            do {
                let ruleList = try await services.networkFilteringService.compileNetworkRules()
                try Task.checkCancellation()
                guard networkingState.networkFilterGeneration == generation, enableNetworkBlocking else { return }
                webView.configuration.userContentController.add(ruleList)
                networkingState.appliedNetworkFiltering = true
                networkingState.hasAttemptedNetworkFiltering = true
            } catch is CancellationError {
                /// Ignore
                return
            } catch {
                guard networkingState.networkFilterGeneration == generation, enableNetworkBlocking else { return }
                /// Ignore Error
                /// we dont want to block the users flow
                networkingState.networkFilterError = error.localizedDescription
                networkingState.hasAttemptedNetworkFiltering = true
            }
        }
    }
}

// MARK: - Popup Blocking
extension WebViewModel {
    private func attachPopupBlocking(to configuration: WKWebViewConfiguration) {
        guard popupBlockingState.popupBlockingScript == nil else { return }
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
            self.popupBlockingState.popupBlockingScript = script
            self.popupBlockingState.appliedPopupBlocking = true
            self.popupBlockingState.popupBlockingError = nil
        } catch {
            self.popupBlockingState.popupBlockingError = error.localizedDescription
            self.popupBlockingState.appliedPopupBlocking = false
        }
    }

    private func detachPopupBlocking() {
        guard let popupBlockingScript = self.popupBlockingState.popupBlockingScript else { return }

        /// This is Function Copied From Custom WKWebView
        let scripts = webView.configuration.userContentController.userScripts
        var scriptsToAddBack: [WKUserScript] = []

        for script in scripts {
            if (popupBlockingScript != script) {
                scriptsToAddBack.append(script)
            }
        }
        webView.configuration.userContentController.removeAllUserScripts()
        for script in scriptsToAddBack {
            webView.configuration.userContentController.addUserScript(script)
        }

        self.popupBlockingState.popupBlockingScript = nil
        self.popupBlockingState.appliedPopupBlocking = false
    }
}

// MARK: - Find
extension WebViewModel {
    public func activateFindOnPage() {
        isFindOnPageShown = true
        findFocusRequestID += 1
    }
    public func deactivateFindOnPage() {
        isFindOnPageShown = false
    }
}

// MARK: - Scripts
extension WebViewModel {

    private static func attachScripts(to controller: WKUserContentController) {
        Self.attachStreamingCompatibility(to: controller)
        Self.attachDOMColorExtractor(to: controller)
        Self.attachOutlookScripts(to: controller)
        Self.attachFillFocusedFieldScript(to: controller)
        Self.attachMarkJS(to: controller)
        Self.attachPictureInPicture(to: controller)
    }

    private static func attachDOMColorExtractor(to controller: WKUserContentController) {
        guard let url = Bundle.main.url(
            forResource: "colorExtractor",
            withExtension: "js"
        ) else {
            fatalError("Missing colorExtractor.js")
        }

        if let js = try? String(contentsOf: url, encoding: .utf8) {
            controller.addUserScript(WKUserScript(
                source: js,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true,
                in: .page
            ))
        }
    }

    /// The CMake WebKit build omits HTMLMediaElement+RemotePlayback.idl, so
    /// assigning video.disableRemotePlayback does not set the reflected HTML
    /// attribute. ManagedMediaSource then waits indefinitely for an AirPlay
    /// alternative. DASH.js prefers that API whenever the property exists.
    /// Fall back to MediaSource only in engines missing the native binding.
    private static func attachStreamingCompatibility(to controller: WKUserContentController) {
        controller.addUserScript(WKUserScript(
            source: """
            (() => {
                if (typeof window.MediaSource === "function" &&
                    typeof window.ManagedMediaSource === "function" &&
                    !("disableRemotePlayback" in HTMLMediaElement.prototype)) {
                    // `undefined` is insufficient: DASH.js uses `in window`.
                    delete window.ManagedMediaSource;
                }
            })();
            """,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: false,
            in: .page
        ))
    }

    private static func attachPictureInPicture(to controller: WKUserContentController) {
        guard let url = Bundle.main.url(
            forResource: "pictureInPicture",
            withExtension: "js"
        ) else {
            fatalError("Missing pictureInPicture.js")
        }
        if let js = try? String(contentsOf: url, encoding: .utf8) {
            controller.addUserScript(WKUserScript(
                source: js,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true,
                in: .page
            ))
        }
    }

    private static func attachMarkJS(to controller: WKUserContentController) {
        guard let url = Bundle.main.url(
            forResource: "mark",
            withExtension: "js"
        ) else {
            fatalError("Missing mark.js")
        }

        if let js = try? String(contentsOf: url, encoding: .utf8) {
            controller.addUserScript(WKUserScript(
                source: js,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true,
                in: .page
            ))
        }
    }

    private static func attachFillFocusedFieldScript(to controller: WKUserContentController) {
        guard let url = Bundle.main.url(
            forResource: "fillFocusedField",
            withExtension: "js"
        ) else {
            fatalError("Missing fillFocusedField.js")
        }

        if let js = try? String(contentsOf: url, encoding: .utf8) {
            controller.addUserScript(WKUserScript(
                source: js,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true,
                in: .page
            ))
        }
    }

    private static func attachOutlookScripts(to controller: WKUserContentController) {
        guard let url = Bundle.main.url(
            forResource: "outlook-notification",
            withExtension: "js"
        ) else {
            fatalError("Missing outlook.js")
        }

        if let outlookJS = try? String(contentsOf: url, encoding: .utf8) {
            controller.addUserScript(WKUserScript(
                source: outlookJS,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true,
                in: .page
            ))
        }
    }
}

// MARK: - Favicon
extension WebViewModel {

    func refreshFaviconURL() {
        guard let pageURL = webView.url else { return }
        let targetOrigin = Self.originIdentifier(for: pageURL)

        let script = """
            (() => {
                const isDark = window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches;
                const links = Array.from(document.querySelectorAll(
                    'link[rel~="icon" i], link[rel="apple-touch-icon" i], link[rel="apple-touch-icon-precomposed" i], link[rel="shortcut icon" i]'
                ));

                const scored = links.map(link => {
                    const rel = (link.getAttribute('rel') || '').toLowerCase();
                    const href = link.href || '';
                    const type = (link.getAttribute('type') || '').toLowerCase();
                    const media = (link.getAttribute('media') || '').toLowerCase();
                    const hrefLower = href.toLowerCase();

                    // Heavily penalize icons intended for the opposite color scheme
                    if (media.includes('prefers-color-scheme')) {
                        const wantsDark = media.includes('dark');
                        if (wantsDark !== isDark) {
                            return { href, score: -100 };
                        }
                    }

                    let score = 0;
                    const isSvg = type.includes('svg') || hrefLower.includes('.svg');
                    const isPng = type.includes('png') || hrefLower.includes('.png');
                    const isIco = type.includes('icon') || hrefLower.includes('.ico');
                    const isApple = rel.includes('apple-touch-icon');

                    // Prefer raster formats over SVG because AppKit NSImage SVG renderer
                    // lacks support for CSS variables, :root styling, and prefers-color-scheme,
                    // which causes many modern SVG favicons (like OpenAI/ChatGPT) to render blank.
                    if (isApple) score += 90;
                    else if (isPng) score += 80;
                    else if (isIco) score += 70;
                    else if (isSvg) score += 20;
                    else score += 30;

                    // Size scoring: standard tab/retina sizes (32x32 to 256x256) get bonus points
                    const sizesAttr = (link.getAttribute('sizes') || '').toLowerCase();
                    const sizes = sizesAttr
                        .split(/\\s+/)
                        .map(s => Number(s.split('x')[0]))
                        .filter(Number.isFinite);

                    const maxSize = sizes.length ? Math.max(...sizes) : 0;
                    if (maxSize >= 32 && maxSize <= 256) {
                        score += 25;
                    } else if (maxSize > 256) {
                        score += 10;
                    } else if (maxSize === 16) {
                        score += 5;
                    }

                    return { href, score };
                });

                scored.sort((a, b) => b.score - a.score);
                const valid = scored.filter(s => s.score > 0 && s.href);
                const themed = (scheme) => links
                    .filter(link => (link.getAttribute('media') || '').toLowerCase()
                        .match(new RegExp('prefers-color-scheme\\\\s*:\\\\s*' + scheme + '\\\\b')))
                    .map(link => link.href)
                    .find(Boolean) || null;
                // GitHub exposes the base URL and switches to a -dark asset in its own script.
                // Prefer PNG here because AppKit does not reliably render every SVG favicon.
                const baseHref = document.querySelector('link[rel~="icon" i][data-base-href]')
                    ?.getAttribute('data-base-href');
                const darkFromBase = baseHref ? new URL(baseHref + '-dark.png', document.baseURI).href : null;
                return {
                    candidates: valid.map(s => s.href),
                    light: themed('light'),
                    dark: themed('dark') || darkFromBase
                };
            })();
            """

        webView.evaluateJavaScript(script) { [weak self] result, _ in
            guard let self else { return }

            Task {  @MainActor in
                // Check that origin hasn't navigated away during evaluation (allows SPA route changes within domain)
                guard Self.originIdentifier(for: self.webView.url) == targetOrigin else { return }

                if let icons = result as? [String: Any] {
                    self.lightFaviconURL = (icons["light"] as? String).flatMap(URL.init(string:))
                    self.darkFaviconURL = (icons["dark"] as? String).flatMap(URL.init(string:))
                }

                if let icons = result as? [String: Any],
                   let candidates = icons["candidates"] as? [String],
                   let bestURL = candidates.compactMap({ URL(string: $0) }).first {
                    self.faviconURL = bestURL
                } else if let single = result as? String, let discoveredURL = URL(string: single) {
                    self.faviconURL = discoveredURL
                } else {
                    self.faviconURL = Self.defaultFaviconURL(for: pageURL)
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
                    let oldOrigin = Self.originIdentifier(for: self.currentURL)
                    let newOrigin = Self.originIdentifier(for: url)
                    self.currentURL = url

                    if oldOrigin != newOrigin {
                        self.lightFaviconURL = nil
                        self.darkFaviconURL = nil
                        self.faviconURL = nil
                        if url != nil {
                            self.refreshFaviconURL()
                        }
                    } else if self.faviconURL == nil, url != nil {
                        self.refreshFaviconURL()
                    }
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
