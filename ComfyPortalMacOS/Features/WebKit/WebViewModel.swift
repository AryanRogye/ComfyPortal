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
import os
import LoggingCore
import Deinit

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
@DeinitClass
final class WebViewModel: Identifiable {


    // MARK: – Public State

    /// ID of the WebViewModel
    let id: UUID

    /// Flag to know if the WebViewModel has been created with a isPrivate flag
    let isPrivate: Bool

    /// Contains Services the WebViewModel needs like networkFiltering, popupFiltering, and the searchCoordinator
    /// which is used when searching and storing into the internal history
    let services: WebViewModelServices

    /// Find Controller holds the controls to allow finding in a page and marking it
    var findController: FindController?

    /// handles decisions the `WKNavigationDelegate` makes
    @ObservationIgnored let popupPresenter = WebPopupPresenter()

    /// Flag to know if find on page is shown or not
    private(set) var isFindOnPageShown: Bool = false

    private(set) var findFocusRequestID = 0

    var findInScreenText: String = ""

    /// Currently isnt used much but for each webview there would be a AI sidebar that could possibly show up
    var showAISidebar: Bool = false

    /// Flag to know if we can go back on the `WKWebView`
    private(set) var canGoBack = false

    /// Flag to know if we can go forward on the `WKWebView`
    private(set) var canGoForward = false

    /// Flag to know if we currently are loading inside of a `WKWebView`
    private(set) var isLoading = false

    /// Current PageTitle on the `WKWebView`
    private(set) var pageTitle: String

    /// Current `URL` of the `WKWebView` can be used for the favicon icon or copying
    private(set) var currentURL: URL?

    /// Current Favicon icon `URL`
    private(set) var faviconURL: URL?
    private(set) var lightFaviconURL: URL?
    private(set) var darkFaviconURL: URL?

    /// Current Estimated Progress while loading inside of a `WKWebView`
    private(set) var estimatedProgress: Double = 0

    /// Errors from loading a `WKWebView`
    private(set) var errorMessage: String = ""

    /// Error that can show up while loading inside of a `WKWebView`
    private(set) var showError = false

    /// Debug Text inside of a `WKWebView` this only works on our custom build of
    /// `ComfyWebKit` though this does not currently work
    private(set) var debugTextCall: String?

    /// Network filtering state flags
    private(set) var networkingState = WebViewNetworkFilteringState()

    @Observable
    @MainActor
    final class WebViewNetworkFilteringState {

        /// Flag to know if we're currently running `WKContentRuleListStore.default().compileContentRuleList`
        /// see [compileRuleList](x-source-tag://NetworkFilteringService_compileRuleList)
        fileprivate(set) var isCompilingNetworkFiltering: Bool = false

        /// Flag to know if we have applied NetworkFiltering rulelist or not
        fileprivate(set) var appliedNetworkFiltering = false

        /// Flag has been set when we have attempted to apply rulelist even if anything has failed
        fileprivate(set) var hasAttemptedNetworkFiltering = false

        /// Error with network filtering
        fileprivate(set) var networkFilterError: String? = nil

        /// Compiling and attaching a network rulelist is done on a seperate `Task`
        /// this makes sure that we can cancel if we ever call back
        @ObservationIgnored fileprivate var networkFilterTask: Task<Void, Never>?
        /// makes sures mutliple triggers dont overlap
        @ObservationIgnored fileprivate var networkFilterGeneration = 0
    }

    /// Popup Blocking State flags
    private(set) var popupBlockingState = PopupBlockingState()

    @Observable
    @MainActor
    final class PopupBlockingState {

        /// Flag to know if we have applied popup blocking or not
        fileprivate(set) var appliedPopupBlocking = false

        /// Errors when we try to apply popupblocking
        fileprivate(set) var popupBlockingError: String? = nil

        /// When we remove the popupblocking, for example lets say the user turns it off in the setting
        /// we need to retain the script so that we can call:
        /// `webView.configuration.userContentController.removeUserScript(popupBlockingScript)`
        fileprivate var popupBlockingScript: WKUserScript?
    }

    /// This is applied when we load a page, we can take a snapshot and extract the most dominant color
    /// in page
    private(set) var dominantColorInPage: NSColor?

    /// Icon Color is applied based on the shade of the `dominantColorInPage`
    private(set) var iconColor: Color?

    /// when icon color is requested we use this to handle color requests in order
    private var colorTaskQueue = TaskQueue()

    /// what is typed in the search field of the `WKWebView`
    var search: String = ""

    /// Flag to know if the search field is currently focused or not
    /// see: [searchViewIsFocused](x-source-tag://SearchView_isSearchFocused)
    var isSearchFocused: Bool = true {
        didSet {
            self.webView?.isSearchFocused = self.isSearchFocused
        }
    }

    /// Flag to know if we're currently observing searchField or not
    @ObservationIgnored
    var isObservingSearchField: Bool = false

    /// Flag to know if reader mode is available
    var isReaderAvailable: Bool = false

    /// Queues up requests to reader availability
    private var readerAvailabilityTaskQueue = TaskQueue()

    /// Flag to know if reader mode is active or not
    var isReaderActive: Bool = false {
        didSet {
            if isReaderActive {
                enableReaderMode()
            }
        }
    }

    /// Queues up reader requests
    private var readerTaskQueue = TaskQueue()

    /// Reader Block that gets populated when reader is activated
    private(set) var readerBlocks: [ArticleBlock] = []

    /// Title and author shown at the top of the reader
    private(set) var readerTitle: String?
    private(set) var readerByline: String?

    /// Flag to know if the `WKWebView` is focused or not
    /// see: [browserContentViewFocused](x-source-tag://BrowserContentView_isSearchFocused)
    var isWebViewFocused: Bool = false {
        /// if webview becomes focused and pid hasnt been set we load it again
        /// this is because if we restore tabs then when we hover these pid's havnt been
        /// loaded yet
        didSet {
            if isWebViewFocused {
                self.updateWebAppearance()
            }
        }
    }

    // MARK: – Settings (read Defaults Framework)

    /// are all initially getting their values from the `Defaults` Framework
    /// since the `SettingsView` does not get each `WebViewModel` it sends out notifications
    /// [desktopModeDidChange](x-source-tag://settingsView_desktopModeDidChange_ns)
    public static let desktopModeDidChange = Notification.Name("WebViewModel.desktopModeDidChange")
    /// [customUserAgentDidChange](x-source-tag://settingsView_customUserAgentDidChange_ns)
    public static let customUserAgentDidChange = Notification.Name("WebViewModel.customUserAgentDidChange")
    /// [autoRetryEnabledDidChange](x-source-tag://settingsView_autoRetryEnabledDidChange_ns)
    public static let autoRetryEnabledDidChange = Notification.Name("WebViewModel.autoRetryEnabledDidChange")
    /// [retryDelayDidChange](x-source-tag://settingsView_retryDelayDidChange_ns)
    public static let retryDelayDidChange = Notification.Name("WebViewModel.retryDelayDidChange")
    /// [searchEngineDidChange](x-source-tag://settingsView_searchEngineDidChange_ns)
    public static let searchEngineDidChange = Notification.Name("WebViewModel.searchEngineDidChange")
    /// [enableNetworkBlockingDidChange](x-source-tag://settingsView_customUserAgentDidChange)
    public static let enableNetworkBlockingDidChange = Notification.Name("WebViewModel.enableNetworkBlockingDidChange")
    /// [enablePopupBlockingDidChange](x-source-tag://settingsView_desktopModeDidChange)
    public static let enablePopupBlockingDidChange = Notification.Name("WebViewModel.enablePopupBlockingDidChange")
    /// This is called internally
    public static let enableProxyDidChange = Notification.Name("WebViewModel.enableProxyDidChange")
    /// [proxyConfigDidChange](x-source-tag://settingsView_postProxyConfigDidChange)
    public static let proxyConfigDidChange = Notification.Name("WebViewModel.proxyConfigDidChange")
    /// [appAppearanceDidChange](x-source-tag://settingsView_appAppearanceDidChange)
    public static let appAppearanceDidChange = Notification.Name("WebViewModel.appAppearanceDidChange")
    /// [didAllowMCPToReadConsoleAndNetwork](x-source-tag://settingsView_didAllowMCPToReadConsoleAndNetwork)
    public static let didAllowMCPToReadConsoleAndNetwork = Notification.Name("WebViewModel.didAllowMCPToReadConsoleAndNetwork")

    /// Observers we keep internally to view NotificationCenter changes
    private var desktopModeObserver                     : NSObjectProtocol?
    private var customUserAgentObserver                 : NSObjectProtocol?
    private var autoRetryObserver                       : NSObjectProtocol?
    private var retryDelayObserver                      : NSObjectProtocol?
    private var searchEngineObserver                    : NSObjectProtocol?
    private var enableNetworkBlockingObserver           : NSObjectProtocol?
    private var enablePopupBlockingObserver             : NSObjectProtocol?
    private var enableProxyObserver                     : NSObjectProtocol?
    private var proxyConfigObserver                     : NSObjectProtocol?
    private var appAppearanceObserver                   : NSObjectProtocol?
    private var allowMCPToReadConsoleAndNetworkObserver : NSObjectProtocol?

    /// Default Values from above
    var desktopMode: Bool                       = Defaults[.desktopMode]
    var customUserAgent: String                 = Defaults[.customUserAgent]
    var autoRetryEnabled: Bool                  = Defaults[.autoRetryEnabled]
    var retryDelay: Int                         = Defaults[.retryDelay]
    var searchEngine: SearchEngine              = Defaults[.searchEngine]
    var enableNetworkBlocking: Bool             = Defaults[.enableNetworkBlocking]
    var enablePopupBlocking: Bool               = Defaults[.enablePopupBlocking]
    var enableProxy: Bool                       = Defaults[.enableProxy]
    var proxyConfig: ProxyConfig?               = Defaults[.proxyConfig]
    var allowMCPToReadConsoleAndNetwork: Bool   = Defaults[.allowMCPToReadConsoleAndNetwork]

    /// `WKWebView` Instance, if this is set to nil, that means we have hibernated
    private(set) var webView: WebViewContainer?
    var pid: pid_t?

    /// `WKWebView` observations we make
    @ObservationIgnored private var kvoTokens: [NSKeyValueObservation] = []

    /// Retry Task so we can load up a max of `maxRetries`
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    /// Current retry count, should be set to 0 when a new url is loaded
    @ObservationIgnored private var retryCount = 0
    @ObservationIgnored private var webContentProcessTerminated = false
    /// max retries to use
    private let maxRetries = 3

    /// Current Loading `URL` Task
    @ObservationIgnored private var pendingLoadTask: Task<Void, Never>?

    /// When we load a url this is the completion that is called, can be set with a loadUrl
    /// with a completion handler function
    @ObservationIgnored private var loadCompletion: (() -> Void)?

    /// Current requested url into the `WKWebView`
    private(set) var requestedURL: URL?

    /// Cookie handling for private tabs
    private static let privateDataStore = WKWebsiteDataStore.nonPersistent()

    /// The cookie storage that the `WebViewModel` was created with
    public let dataStoreCreatedWith: WKWebsiteDataStore

    /// Performance Task, loads in a interval
    private var perfMonitor: Task<Void, Never>?

    /// Javascript configuring for this current WKWebView
    var javascript: String = ""

    /// Created At flag to make sure we know when the `WebViewModel` was created at
    /// during hibernation this is set to nil
    var lastActiveAt: Date? = nil

    /// True while the tab shows ComfyPortal's native new tab page instead of a website
    /// Set by `showNewTabPage()`, cleared by the next navigation in `load(_:)`.
    private(set) var isShowingNewTabPage = false

    /// True when a new version is found, set by `showWhatsNewPage()` cleared by the navigation in `load(_:)`
    private(set) var isShowingWhatsNewPage = false

    /// True when a agent is working in the tab
    var isWorkingInBackground = false

    /// Profile for the `WebViewModel`
    var profile: BrowserProfile

    /// Flag to know if the webview is in fullscreen or not
    var isWebViewInFullscreen: Bool {
        webView?.fullscreenState == .inFullscreen ? true : false
    }

    /// Badge count
    var badgeCount: Int = 0

    /// The newest console messages from this tab, oldest first, so an agent can read them.
    /// Kept in memory only. Stays empty unless the user turns on console access in settings.
    @ObservationIgnored private(set) var consoleMessages: [String] = []

    /// One request a page made. `finishedAt` stays nil until it's done.
    struct NetworkRequestEntry: Identifiable, Codable {
        /// ID of the request
        let id: UInt64
        /// method of the request
        let method: String
        /// url of the request
        let url: URL
        /// when the url started
        let startedAt: Date
        /// when the url finished
        var finishedAt: Date?
        /// status of the request/response
        var status: Int?
        /// any error
        var error: String?
    }

    /// Network Requests
    @ObservationIgnored private(set) var networkRequests: [NetworkRequestEntry] = []

    /// Performance Variables
    private(set) var memory: Double?
    private(set) var threadCount: Int?
    private(set) var cpu: Double?
    private(set) var isFrozen = false
    private(set) var isHibernated = false
    private(set) var snapshot: NSImage?

    @DeinitAttach
    init(id: UUID = UUID(), pageTitle: String? = nil, isPrivate: Bool = false, services: WebViewModelServices, profile: BrowserProfile, withConfiguration configuration: WKWebViewConfiguration? = nil) {
        self.id = id
        self.isPrivate = isPrivate
        self.pageTitle = pageTitle ?? Defaults[.searchEngine].rawValue
        self.services = services
        self.dataStoreCreatedWith = profile.websiteDataStore()
        self.profile = profile


        let config: WKWebViewConfiguration

        if let configuration {
            /// WebKit's copy of the opener's configuration still shares the opener's
            /// user content controller. Give this tab its own so scripts are not added
            /// twice and closing either tab does not remove the other tab's message handlers.
            configuration.userContentController = WKUserContentController()
            config = configuration
            config.websiteDataStore = isPrivate ? Self.privateDataStore : profile.websiteDataStore()
        } else {
            config = WKWebViewConfiguration()
            WebExtensionHostStore.shared.host(for: profile).configure(config)
            config.preferences.javaScriptCanOpenWindowsAutomatically = false
            config.preferences.isElementFullscreenEnabled = true
            config.preferences.setAllowsPictureInPictureMediaPlayback(true)
            // Required for `_inspector.show()`; `isInspectable` only covers remote Safari inspection.
            config.preferences._developerExtrasEnabled = true
            // Sends page console messages to the app. They are only saved if the user allows it in MCP settings.
            config._shouldSendConsoleLogsToUIProcessForTesting = true
            // allow app badges
            config.preferences._appBadgeEnabled = true
            config.mediaTypesRequiringUserActionForPlayback = []
            config.allowsAirPlayForMediaPlayback = true
            config.preferences.inactiveSchedulingPolicy = .none
            config.websiteDataStore = isPrivate ? Self.privateDataStore : profile.websiteDataStore()
        }

        Self.applyProxySettings(to: config.websiteDataStore)
        if !ProcessInfo.isSwiftUIPreview {
            Self.attachScripts(to: config.userContentController)
        }

        /// Apply these flags on finish
        var popupBlockingScript: WKUserScript? = nil
        var popupBlockingError: String? = nil
        var appliedPopupBlocking: Bool = false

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
                popupBlockingScript = config.userContentController.addUserScriptIfNeeded(script)
                appliedPopupBlocking = true
            } catch {
                popupBlockingError = error.localizedDescription
                appliedPopupBlocking = false
            }
        }

        let wv = WebViewContainer(frame: .zero, configuration: config)
        wv.allowsBackForwardNavigationGestures = true

        // GPU rendering optimizations
        wv.layer?.isOpaque = true
        wv.layer?.drawsAsynchronously = true
        wv.layer?.shouldRasterize = false          // let the GPU composite live
        wv.isInspectable = true

        self.webView = wv

        self.findController = .init(webView: wv)

        self.popupBlockingState.popupBlockingScript = popupBlockingScript
        self.popupBlockingState.popupBlockingError = popupBlockingError
        self.popupBlockingState.appliedPopupBlocking = appliedPopupBlocking

        WebExtensionHostStore.shared.host(for: profile).register(id: id, wv)

        if !ProcessInfo.isSwiftUIPreview {
            attachNetworkFilters()
        }

        updateWebAppearance()
        applyUserAgent()
        startObserving()

        if !ProcessInfo.isSwiftUIPreview {
            attachAllObservers()
        }
    }

    @MainActor
    @DeinitAttach
    deinit {
        webView?.pendingClick = nil
        webView?.onFocus = nil
        clearKVOTokens()
        retryTask?.cancel()
        perfMonitor?.cancel()
        pendingLoadTask?.cancel()
        networkingState.networkFilterTask?.cancel()

        removeAllObservers()
    }

    public func removeAllObservers() {
        func remove(_ observer: NSObjectProtocol) {
            NotificationCenter.default.removeObserver(observer)
        }

        if let enableProxyObserver { remove(enableProxyObserver) }
        if let proxyConfigObserver { remove(proxyConfigObserver) }
        if let enablePopupBlockingObserver { remove(enablePopupBlockingObserver) }
        if let enableNetworkBlockingObserver { remove(enableNetworkBlockingObserver) }
        if let desktopModeObserver { remove(desktopModeObserver ) }
        if let customUserAgentObserver { remove(customUserAgentObserver) }
        if let autoRetryObserver { remove(autoRetryObserver) }
        if let retryDelayObserver { remove(retryDelayObserver) }
        if let searchEngineObserver { remove(searchEngineObserver) }
        if let appAppearanceObserver { remove(appAppearanceObserver) }
        if let allowMCPToReadConsoleAndNetworkObserver { remove(allowMCPToReadConsoleAndNetworkObserver) }

        enableProxyObserver = nil
        proxyConfigObserver = nil
        enablePopupBlockingObserver = nil
        enableNetworkBlockingObserver = nil
        desktopModeObserver = nil
        customUserAgentObserver = nil
        autoRetryObserver = nil
        retryDelayObserver = nil
        searchEngineObserver = nil
        appAppearanceObserver = nil
        allowMCPToReadConsoleAndNetworkObserver = nil
    }

    public func clearKVOTokens() {
        kvoTokens.removeAll()
    }

    func loadHome() {
        retryCount = 0
        badgeCount = 0
        showError = false
        load(searchEngine.homeURL)
    }

    func showNewTabPage() {
        createPage(called: "New Tab") { [weak self] in
            guard let self else { return }
            isShowingNewTabPage = true
        }
    }

    func showWhatsNewPage() {
        print("Showing Whats New Page")
        createPage(called: "Whats New") { [weak self] in
            guard let self else { return }
            isShowingWhatsNewPage = true
        }
    }

    private func createPage(called title: String, completionHandler: @escaping () -> Void) {
        retryTask?.cancel()
        retryTask = nil
        pendingLoadTask?.cancel()
        pendingLoadTask = nil
        retryCount = 0
        badgeCount = 0
        showError = false
        requestedURL = nil
        search = ""
        pageTitle = title
        isSearchFocused = false
        completionHandler()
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

    public func clearError() {
        webContentProcessTerminated = false
        self.showError = false
    }

    /// Navigates to a URL string or performs a Google search.
    func loadURL(_ input: String) {
        retryCount = 0
        badgeCount = 0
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

    public func loadURL(_ url: URL, completionHandler: @escaping () -> Void) {
        retryCount = 0
        badgeCount = 0
        showError = false
        loadCompletion = completionHandler
        load(url)
    }

    func navigationDidFinish() {
        loadCompletion?()
        loadCompletion = nil
    }

    public func loadURL(_ url: URL) {
        retryCount = 0
        badgeCount = 0
        showError = false
        load(url)
    }

    /// Copies another tab's back/forward history into this tab, landing on `url`.
    /// Setting `interactionState` skips `load(_:)`, so the URLs are recorded here.
    /// Without `requestedURL`, waking this tab from hibernation would load home.
    ///
    /// Example: splitting onto a tab at `https://example.com/other` gives the split
    /// the same history, with `requestedURL == https://example.com/other`.
    func restoreHistory(_ interactionState: Any, showing url: URL) {
        retryTask?.cancel(); retryTask = nil
        pendingLoadTask?.cancel()
        pendingLoadTask = nil
        retryCount = 0
        badgeCount = 0
        showError = false
        requestedURL = url
        currentURL = url
        isShowingNewTabPage = false
        isShowingWhatsNewPage = false
        webView?.interactionState = interactionState
    }

    /// this is required because apple requires openUrl to work
    private func load(_ url: URL) {
        logNavigation("App requested navigation autoRetryPending=\(retryTask != nil)")
        retryTask?.cancel(); retryTask = nil
        pendingLoadTask?.cancel()
        pendingLoadTask = nil
        webContentProcessTerminated = false
        requestedURL = url
        isShowingNewTabPage = false
        isShowingWhatsNewPage = false
        guard !isPrivate, let sessionStore = MicrosoftSessionStore.store(for: dataStoreCreatedWith), !sessionStore.isReady else {
            webView?.load(URLRequest(url: url))
            return
        }
        pendingLoadTask = Task { [weak self] in
            await sessionStore.prepareForNavigation()
            guard !Task.isCancelled, let self else { return }
            self.webView?.load(URLRequest(url: url))
            self.pendingLoadTask = nil
        }
    }

    func goBack() {
        logNavigation("App requested back navigation autoRetryPending=\(retryTask != nil)")
        retryTask?.cancel(); retryTask = nil
        webView?.goBack()
    }
    func goForward() {
        logNavigation("App requested forward navigation autoRetryPending=\(retryTask != nil)")
        retryTask?.cancel(); retryTask = nil
        webView?.goForward()
    }

    enum ReloadSource: String {
        case user
        case retryButton
        case desktopModeChanged
        case userAgentChanged
    }

    func reload(source: ReloadSource = .user) {
        logNavigation("Reload requested source=\(source.rawValue) afterTermination=\(webContentProcessTerminated) autoRetryPending=\(retryTask != nil)")
        retryTask?.cancel(); retryTask = nil
        retryCount = 0
        badgeCount = 0
        showError = false
        let shouldRetryInitialLoad = webContentProcessTerminated && webView?.backForwardList.currentItem == nil
        webContentProcessTerminated = false
        if pendingLoadTask != nil || shouldRetryInitialLoad, let requestedURL {
            load(requestedURL)
            return
        }
        webView?.reload()
    }

    func stopLoading() {
        if retryTask != nil {
            logNavigation("Stopped loading and cancelled pending auto-retry")
        }
        retryTask?.cancel(); retryTask = nil
        pendingLoadTask?.cancel()
        pendingLoadTask = nil
        webView?.stopLoading()
    }

    func applyUserAgent() {
        webView?.customUserAgent = desktopMode ? customUserAgent : nil
    }

    /// Records reload diagnostics using tab and process identifiers without page data.
    func logNavigation(_ event: @autoclosure () -> String, isError: Bool = false) {
        guard Defaults[.enableAppLogging], !isPrivate else { return }
        let livePID = webView?._webProcessIdentifier
        let message =
            "\(event()) tab=\(id) pid=\(livePID ?? 0) lastKnownPID=\(pid ?? 0) focused=\(isWebViewFocused) attached=\(webView?.window != nil)"
        if isError {
            AppLogging[.navigation].error(message)
        } else {
            AppLogging[.navigation].log(message)
        }
    }
}

// MARK: - Errors
extension WebViewModel {
    func handleLoadFailure(_ error: Error, phase: String) {
        let error = error as NSError
        let failure = "Navigation failed phase=\(phase) domain=\(error.domain) code=\(error.code)"
        guard !webContentProcessTerminated else {
            logNavigation("\(failure) retry=ignoredAfterTermination")
            return
        }
        if error.domain == NSURLErrorDomain,
           error.code == NSURLErrorCancelled {
            logNavigation("\(failure) retry=cancelledNavigation")
            return
        }

        guard autoRetryEnabled, retryCount < maxRetries else {
            logNavigation("\(failure) retry=none autoRetryEnabled=\(autoRetryEnabled) attempts=\(retryCount)", isError: true)
            showError = true
            errorMessage = error.localizedDescription
            return
        }
        retryCount += 1
        let attempt = retryCount
        logNavigation("\(failure) retry=scheduled attempt=\(attempt) delaySeconds=\(retryDelay)")
        retryTask?.cancel()
        retryTask = Task { [weak self, retryDelay] in
            try? await Task.sleep(for: .seconds(retryDelay))
            guard !Task.isCancelled, let self else { return }
            self.retryTask = nil
            self.logNavigation("Automatic reload requested attempt=\(attempt)")
            self.webView?.reload()
        }
    }

    /// Leaves recovery to the Retry button when WebKit loses the page's content process.
    func handleWebContentProcessTermination(reason: String) {
        logNavigation("Content process terminated reason=\(reason) autoRetryPending=\(retryTask != nil) pendingLoad=\(pendingLoadTask != nil) recovery=manual", isError: true)
        retryTask?.cancel()
        retryTask = nil
        pendingLoadTask?.cancel()
        pendingLoadTask = nil
        webContentProcessTerminated = true

        perfMonitor?.cancel()
        perfMonitor = nil
        pid = nil
        memory = nil
        cpu = nil
        threadCount = nil
        isFrozen = false

        guard !isShowingNewTabPage, !isShowingWhatsNewPage else { return }
        errorMessage = "This page crashed."
        showError = true
    }
}

// MARK: - Hibernation
extension WebViewModel {
    /// Shows a favicon for a tab without loading its page in a `WKWebView`.
    /// The tab row asks `FaviconService` for an icon using `currentURL`, so setting
    /// it to the URL the tab would open is enough. The service then tries
    /// `/favicon.ico`, FaviconFinder, and the Google/DuckDuckGo icon CDNs.
    /// Call after `hibernate()` for restored tabs that are not active at launch.
    ///
    /// Example: a restored tab for `https://github.com/apple/swift` shows
    /// GitHub's icon, and `wake()` later loads the page from `requestedURL`.
    func loadFaviconWithoutOpening(_ url: URL? = nil) {
        guard let url = url ?? requestedURL else { return }
        currentURL = url
    }

    func hibernate() {
        guard !isHibernated, let webView else { return }

        logNavigation("Tab hibernating")
        stopLoading()
        detachNetworkFilters()

        perfMonitor?.cancel()
        perfMonitor = nil

        kvoTokens.removeAll()

        webView.navigationDelegate = nil
        webView.uiDelegate = nil

        closeExtension()
        webView.removeFromSuperview()

        findController = nil
        DeinitRegistry.shouldDeinit(webView)
        self.webView = nil

        pid = nil
        memory = nil
        cpu = nil
        threadCount = nil
        isFrozen = false

        snapshot = nil
        canGoBack = false
        canGoForward = false
        isLoading = false
        estimatedProgress = 0
        lastActiveAt = nil
        isHibernated = true
        isWorkingInBackground = false
        clearConsoleMessages()
        clearNetworkRequestMessages()
    }

    func wake(initialUrl: URL? = nil) {
        guard isHibernated else { return }

        logNavigation("Tab waking")
        let wv = createWebView()

        self.webView = wv
        self.findController = FindController(webView: wv)

        updateWebAppearance()
        applyUserAgent()
        startObserving()

        if !ProcessInfo.isSwiftUIPreview {
            attachNetworkFilters()
        }

        isHibernated = false

        if let initialUrl {
            loadURL(initialUrl)
        } else if let requestedURL {
            loadURL(requestedURL)
        } else if !isShowingNewTabPage && !isShowingWhatsNewPage {
            loadHome()
        }
    }

    private func createWebView() -> WebViewContainer {
        let config = WKWebViewConfiguration()

        WebExtensionHostStore.shared.host(for: profile).configure(config)

        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.preferences.isElementFullscreenEnabled = true
        config.preferences.setAllowsPictureInPictureMediaPlayback(true)
        // Required for `_inspector.show()`; `isInspectable` only covers remote Safari inspection.
        config.preferences._developerExtrasEnabled = true
        // Sends page console messages to the app. They are only saved if the user allows it in MCP settings.
        config._shouldSendConsoleLogsToUIProcessForTesting = true
        // allow app badges
        config.preferences._appBadgeEnabled = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsAirPlayForMediaPlayback = true
        config.preferences.inactiveSchedulingPolicy = .none

        config.websiteDataStore = isPrivate ? Self.privateDataStore : dataStoreCreatedWith

        Self.applyProxySettings(to: config.websiteDataStore)

        if !ProcessInfo.isSwiftUIPreview {
            Self.attachScripts(to: config.userContentController)
        }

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

                popupBlockingScript = config.userContentController.addUserScriptIfNeeded(script)
                appliedPopupBlocking = true
            } catch {
                popupBlockingError = error.localizedDescription
            }
        }

        popupBlockingState.popupBlockingScript = popupBlockingScript
        popupBlockingState.popupBlockingError = popupBlockingError
        popupBlockingState.appliedPopupBlocking = appliedPopupBlocking

        let wv = WebViewContainer(
            frame: .zero,
            configuration: config
        )

        wv.allowsBackForwardNavigationGestures = true

        wv.layer?.isOpaque = true
        wv.layer?.drawsAsynchronously = true
        wv.layer?.shouldRasterize = false

        wv.isInspectable = true

        WebExtensionHostStore.shared.host(for: profile).register(id: id, wv)

        return wv
    }
}

// MARK: - Appearance
extension WebViewModel {
    public func loadImage(completion: @escaping (NSImage?) -> Void) {
        guard let webView else {
            completion(nil)
            return
        }
        webView.takeSnapshot(with: nil) { image, error in
            guard error == nil else {
                completion(nil)
                return
            }

            self.snapshot = image
            completion(image)
        }
    }
}

// MARK: – KVO
extension WebViewModel {
    private func startObserving() {
        guard let webView else { return }
        kvoTokens.append(
            webView.observe(\.canGoBack, options: .new) { [weak self] _, change in
                guard let self else { return }
                let val = change.newValue ?? false
                Task { @MainActor [weak self] in self?.canGoBack = val }
            }
        )
        kvoTokens.append(
            webView.observe(\.underPageBackgroundColor, options: [.initial, .new]) { [weak self] webView, _ in
                guard let self else { return }
                Task { @MainActor in
                    if let color = webView.underPageBackgroundColor {
                        self.dominantColorInPage = color
                        if color.isDark() {
                            self.iconColor = .white.opacity(0.8)
                        } else {
                            self.iconColor = .black.opacity(0.8)
                        }
                    }
                }
            }
        )
        kvoTokens.append(
            webView.observe(\.canGoForward, options: .new) { [weak self] _, change in
                guard let self else { return }
                let val = change.newValue ?? false
                Task { @MainActor [weak self] in self?.canGoForward = val }
            }
        )
        kvoTokens.append(
            webView.observe(\.isLoading, options: .new) { [weak self] _, change in
                guard let self else { return }
                let val = change.newValue ?? false
                Task { @MainActor [weak self] in
                    self?.isLoading = val
                    self?.updateWebAppearance()
                    self?.checkIfCanUseReader()
                    if !val { self?.checkIfGmailAndAttachBadge() }
                }
            }
        )
        kvoTokens.append(
            webView.observe(\.title, options: .new) { [weak self] _, change in
                guard let self else { return }
                // WebKit can clear the title while a navigation is in flight.
                // Preserve this tab's last title until a new one is available.
                guard let title = change.newValue ?? nil,
                      !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                Task { @MainActor [weak self] in self?.pageTitle = title }
            }
        )
        startObservingFaviconURL()
        kvoTokens.append(
            webView.observe(\.estimatedProgress, options: .new) { [weak self] _, change in
                guard let self else { return }
                let val = change.newValue ?? 0
                Task { @MainActor [weak self] in self?.estimatedProgress = val }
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

    public func attachAllObservers() {
        if !isObservingSearchField { observeSearchField() }
        if appAppearanceObserver == nil { observeAppAppearance() }
        if proxyConfigObserver == nil { observeProxyConfig() }
        if enableProxyObserver == nil { observeEnableProxy() }
        if enableNetworkBlockingObserver == nil { observeEnableNetworkBlocking() }
        if enablePopupBlockingObserver == nil { observeEnablePopupBlocking() }
        if desktopModeObserver == nil { observeDesktopMode() }
        if customUserAgentObserver == nil { observeCustomUserAgent() }
        if autoRetryObserver == nil { observeAutoRetryEnabled() }
        if retryDelayObserver == nil { observeRetryDelay() }
        if searchEngineObserver == nil { observeSearchEngine() }
        if allowMCPToReadConsoleAndNetworkObserver == nil { observeAllowMCPToReadConsoleAndNetwork() }
    }

    public func observeAllowMCPToReadConsoleAndNetwork() {
        allowMCPToReadConsoleAndNetworkObserver = NotificationCenter.default.addObserver(
            forName: Self.didAllowMCPToReadConsoleAndNetwork,
            object: nil,
            queue: .main)
        { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.allowMCPToReadConsoleAndNetwork = Defaults[.allowMCPToReadConsoleAndNetwork]
                if !self.allowMCPToReadConsoleAndNetwork {
                    self.clearConsoleMessages()
                    self.clearNetworkRequestMessages()
                }
            }
        }
    }

    public func observeSearchField() {
        isObservingSearchField = true
        withObservationTracking {
            _ = isSearchFocused;
            _ = currentURL;
            _ = pageTitle
        } onChange: { [weak self] in
            DispatchQueue.main.async {
                guard let self else { return }

                if !self.isSearchFocused {
                    if let currentURL = self.currentURL {
                        self.search = currentURL.absoluteString
                    }
                }

                self.observeSearchField()
            }
        }
    }

    public func observeAppAppearance() {
        appAppearanceObserver = NotificationCenter.default.addObserver(
            forName: Self.appAppearanceDidChange,
            object: nil,
            queue: .main)
        { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.updateWebAppearance()
            }
        }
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
                guard let webView = self.webView else { return }
                self.enablePopupBlocking = Defaults[.enablePopupBlocking]
                if self.enablePopupBlocking {
                    self.attachPopupBlocking(to: webView.configuration)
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
                self.reload(source: .desktopModeChanged)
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
                self.reload(source: .userAgentChanged)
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

// MARK: - Picture In Picture
extension WebViewModel {
    public func togglePictureInPicture() {
        performPictureInPictureAction("toggle")
    }

    public func enterPictureInPicture() {
        performPictureInPictureAction("enter")
    }

    public func exitPictureInPicture() {
        performPictureInPictureAction("exit")
    }

    private func performPictureInPictureAction(_ action: String) {
        guard let webView else { return }
        // Await the JS promise so media API failures reach the native log.
        webView.callAsyncJavaScript(
            """
            if (!window.__comfyPiP) {
                return { success: false, reason: "script-not-installed" };
            }
            return await window.__comfyPiP[action]();
            """,
            arguments: ["action": action],
            in: nil,
            in: .page
        ) { result in
//            switch result {
//            case .success(let value):
//
//                print("[PiP] \(action):", value)
//            case .failure(let error):
//                print("[PiP] \(action) error:", error)
//            }
        }
    }
}

// MARK: - Gmail Badge
extension WebViewModel {
    private func checkIfGmailAndAttachBadge() {
        guard let webView else { return }
        guard !isHibernated else { return }

        guard webView.url?.host() == "mail.google.com" else { return }

        guard let url = Bundle.main.url(
            forResource: "gmail_unread_count",
            withExtension: "js"
        ) else {
            fatalError("Missing gmail_unread_count.js")
        }
        guard let js = try? String(contentsOf: url, encoding: .utf8) else { return }
        webView.evaluateJavaScript(js)
    }
}

// MARK: - Reader Mode
extension WebViewModel {
    private func checkIfCanUseReader() {
        guard let webView else { return }

        self.isReaderActive = false
        self.readerBlocks.removeAll()
        self.isReaderAvailable = false

        readerAvailabilityTaskQueue.enqueue {
            guard let result = try? await webView.evaluateJavaScript("window.comfyIsReaderAvailable()") else {
                print("[checkIfCanUseReader] returned nil")
                return
            }
            self.isReaderAvailable = result as? Bool ?? false
            print("Can Use Reader: \(self.isReaderAvailable)")
        }
    }
    private func enableReaderMode() {
        guard let webView else { return }
        guard let url = Bundle.main.url(
            forResource: "reader",
            withExtension: "js"
        ) else {
            fatalError("Missing reader.js")
        }
        /// grab the js
        guard let js = try? String(contentsOf: url, encoding: .utf8) else {
            print("cant convert reader.js to string")
            return
        }

        self.readerBlocks.removeAll()

        readerTaskQueue.enqueue {
            guard let json = try? await webView.evaluateJavaScript(
            """
            \(js)
            tuckReader()
            """
            ) as? String else {
                print("Reader didn't return any text")
                self.isReaderActive = false
                return
            }

            guard let page = try? JSONDecoder().decode(ReaderPage.self, from: Data(json.utf8)) else {
                print("Cant Decode Reader Output into a Page")
                self.isReaderActive = false
                return
            }

            /// Reader got turned off, or the page changed, while we were waiting
            guard self.isReaderActive else { return }

            /// No blocks means there was no article to show, so turn the button back off
            guard !page.blocks.isEmpty else {
                print("Reader found no article")
                self.isReaderActive = false
                return
            }

            self.readerTitle = page.title
            self.readerByline = page.byline
            self.readerBlocks = page.blocks
        }
    }
}

// MARK: - Console Messages
extension WebViewModel {
    /// Saves one console message with the time and site it came from.
    /// Some sites log nonstop, so this keeps the newest 200 and shortens very long ones.
    ///
    /// Example: `[14:03:22 localhost] Failed to load user`
    func addConsoleMessage(_ message: String) {
        guard allowMCPToReadConsoleAndNetwork else { return }

        let time = Date.now.formatted(.verbatim(
            "\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\(second: .twoDigits)",
            timeZone: .current,
            calendar: .current
        ))
        let site = webView?.url?.host() ?? "unknown"

        // Hides common secrets in URLs. Secrets logged any other way are still saved.
        // Example: `/log?auth=abc123&x=1` -> `/log?auth=[hidden]&x=1`
        let safeMessage = message.replacing(
            #/([?&#](?:auth|token|access_token|id_token|refresh_token|api_key|key|code|sig|signature|password)=)[^&\s]+/#
                .ignoresCase()
        ) { "\($0.output.1)[hidden]" }
        let text = safeMessage.count > 2_000 ? safeMessage.prefix(2_000) + "... (shortened)" : safeMessage

        consoleMessages.append("[\(time) \(site)] \(text)")
        if consoleMessages.count > 200 {
            consoleMessages.removeFirst(consoleMessages.count - 200)
        }
    }

    func clearConsoleMessages() {
        consoleMessages.removeAll()
    }
}

// MARK: - Network Messages
extension WebViewModel {
    /// Adds a request to the list when the page asks for something.
    func didMakeNetworkRequest(resourceLoad: _WKResourceLoadInfo, request: URLRequest) {
        guard allowMCPToReadConsoleAndNetwork, !isPrivate, let url = request.url else { return }

        // The page itself is loading, so start a fresh list for it.
        // `parentFrame` is nil only for the main page, not for iframes.
        if resourceLoad.resourceType == .document && resourceLoad.parentFrame == nil {
            clearNetworkRequestMessages()
        }

        networkRequests.append(NetworkRequestEntry(
            id: resourceLoad.resourceLoadID,
            method: request.httpMethod ?? "GET",
            url: url,
            startedAt: resourceLoad.eventTimestamp
        ))

        // Keep only the newest 200.
        if networkRequests.count > 200 {
            networkRequests.removeFirst(networkRequests.count - 200)
        }
    }

    /// Finds the matching request and fills in how it went.
    func didFinishNetworkRequest(resourceLoad: _WKResourceLoadInfo, response: URLResponse?, error: (any Error)?) {
        // No match usually means it came from cache, so there's nothing to update.
        guard let index = networkRequests.lastIndex(where: { $0.id == resourceLoad.resourceLoadID }) else { return }

        networkRequests[index].finishedAt = resourceLoad.eventTimestamp
        networkRequests[index].status = (response as? HTTPURLResponse)?.statusCode
        networkRequests[index].error = error?.localizedDescription
    }

    private func clearNetworkRequestMessages() {
        self.networkRequests.removeAll()
    }
}

// MARK: - Web Inspector
extension WebViewModel {
    /// Runs code in the Web Inspector's console, even if the inspector isn't open.
    /// The inspector can take a moment to load, so this keeps trying for about 5 seconds.
    public func runInInspectorConsole(_ code: String) async {
        guard allowMCPToReadConsoleAndNetwork else { return }
        guard let inspector = webView?._inspector else { return }

        // Loads the inspector without showing it. Does nothing if it's already loaded.
        inspector.connect()

        for _ in 0..<50 {
            let didRun = try? await inspector.inspectorWebView()?.callAsyncJavaScript(
                """
                if (!window.InspectorFrontendAPI?._loaded) return false;
                if (!window.WI?.runtimeManager?.activeExecutionContext) return false;
                WI.consoleLogViewController.consolePromptTextCommitted(null, code);
                return true;
                """,
                arguments: ["code": code],
                in: nil,
                contentWorld: .page
            )

            if didRun as? Bool == true {
                closeHiddenInspector()
                return
            }
            try? await Task.sleep(for: .milliseconds(100))
        }

        closeHiddenInspector()
        print("Inspector console never became ready")
    }
    /// Shows or hides WebKit's native Web Inspector for this tab.
    /// Uses the `_WKInspector` SPI the custom WebKit build already exposes,
    /// so WebKit decides where the inspector goes (attached or its own window).
    public func toggleWebInspector() {
        guard let inspector = webView?._inspector else { return }
        if inspector.isVisible {
            inspector.hide()
        } else {
            inspector.show()
        }
    }

    /// Moves a docked inspector into the web view's current superview.
    ///
    /// WebKit adds the docked inspector as a sibling of the web view, so when
    /// `WebView.makeNSView` moves the web view into a new `WebViewHost`
    /// (for example after switching tabs), the inspector stays behind in the
    /// old host and the page is left shrunk next to an empty gap.
    ///
    /// Changing `_inspectorAttachmentView` makes WebKit re-run its attach on the
    /// side the user picked. Calling `_inspector.attach()` would reset it to bottom.
    func reattachWebInspectorToCurrentHost() {
        guard let webView, webView._inspector.isVisible else { return }
        webView._inspectorAttachmentView = nil
        webView._inspectorAttachmentView = webView
    }

    /// Shuts down an inspector that was loaded in the background.
    /// Leaves it alone if it's open on screen. Closing also erases its console history.
    public func closeHiddenInspector() {
        guard let inspector = webView?._inspector else { return }
        guard inspector.isConnected && !inspector.isVisible else { return }
        inspector.close()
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
        guard let webView else { return }
        Self.applyProxySettings(to: webView.configuration.websiteDataStore)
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
            self.popupBlockingState.popupBlockingScript = configuration.userContentController.addUserScriptIfNeeded(script)
            self.popupBlockingState.appliedPopupBlocking = true
            self.popupBlockingState.popupBlockingError = nil
        } catch {
            self.popupBlockingState.popupBlockingError = error.localizedDescription
            self.popupBlockingState.appliedPopupBlocking = false
        }
    }

    private func detachPopupBlocking() {
        guard let popupBlockingScript = self.popupBlockingState.popupBlockingScript else { return }
        webView?.configuration.userContentController.removeUserScript(popupBlockingScript)
        self.popupBlockingState.popupBlockingScript = nil
        self.popupBlockingState.appliedPopupBlocking = false
    }
}

// MARK: - Extensions
extension WebViewModel {
    public func activateExtension() {
        guard let webView else { return }
        WebExtensionHostStore.shared.host(for: profile).activate(webView)
    }
    public func closeExtension() {
        guard let webView else { return }
        WebExtensionHostStore.shared.host(for: profile).close(webView)
    }
}

// MARK: - Network Filtering
extension WebViewModel {
    func retryNetworkFilters() {
        networkingState.networkFilterError = nil
        networkingState.hasAttemptedNetworkFiltering = false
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
            webView?.configuration.userContentController.remove(ruleList)
        }
    }

    // Function Attaches Network Filtering Rules to the webview
    private func attachNetworkFilters() {
        guard enableNetworkBlocking else { return }
        if networkingState.appliedNetworkFiltering || networkingState.hasAttemptedNetworkFiltering {
            return
        }

        /// Check Cache first
        if let cachedRuleList = services.networkFilteringService.ruleList {
            self.webView?.configuration.userContentController.add(cachedRuleList)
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
        networkingState.networkFilterTask = Task { [weak self] in
            guard let self else { return }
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
                webView?.configuration.userContentController.add(ruleList)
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

// MARK: - Appearance
extension WebViewModel {
    public func updateWebAppearance() {
        guard let webView else { return }
        webView.appearance = AppAppearanceManager.shared.appearance.nsAppearance
    }
}

// MARK: - Scripts
extension WKUserContentController {
    /// A reused web view configuration may already contain the bundled scripts.
    @discardableResult
    func addUserScriptIfNeeded(_ script: WKUserScript) -> WKUserScript {
        if let existing = userScripts.first(where: {
            $0.source == script.source &&
            $0.injectionTime == script.injectionTime &&
            $0.isForMainFrameOnly == script.isForMainFrameOnly
        }) { return existing }
        addUserScript(script)
        return script
    }
}

extension WebViewModel {

    private static func attachScripts(to controller: WKUserContentController) {
        Self.attachStripGradient(to: controller)
        Self.attachStreamingCompatibility(to: controller)
        Self.attachOutlookScripts(to: controller)
        Self.attachFillFocusedFieldScript(to: controller)
        Self.attachMarkJS(to: controller)
        Self.attachElementsOnPage(to: controller)
        Self.attachScrollTabJs(to: controller)
        Self.attachPictureInPicture(to: controller)
        Self.attachIsReaderAvailable(to: controller)
    }

    private static func attachIsReaderAvailable(to controller: WKUserContentController) {
        guard let url = Bundle.main.url(
            forResource: "readerAvailability",
            withExtension: "js"
        ) else {
            fatalError("Missing readerAvailability.js")
        }

        if let js = try? String(contentsOf: url, encoding: .utf8) {
            controller.addUserScriptIfNeeded(WKUserScript(
                source: js,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true,
                in: .page
            ))
        }
    }

    private static func attachStripGradient(to controller: WKUserContentController) {
        guard let url = Bundle.main.url(
            forResource: "strip-gradient",
            withExtension: "js"
        ) else {
            fatalError("Missing strip-gradient.js")
        }

        if let js = try? String(contentsOf: url, encoding: .utf8) {
            controller.addUserScriptIfNeeded(WKUserScript(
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
        controller.addUserScriptIfNeeded(WKUserScript(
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
            controller.addUserScriptIfNeeded(WKUserScript(
                source: js,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true,
                in: .page
            ))
        }
    }

    private static func attachElementsOnPage(to controller: WKUserContentController) {
        guard let url = Bundle.main.url(
            forResource: "elementsOnPage",
            withExtension: "js"
        ) else {
            fatalError("Missing elementsOnPage.js")
        }

        if let js = try? String(contentsOf: url, encoding: .utf8) {
            controller.addUserScriptIfNeeded(WKUserScript(
                source: js,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true,
                in: .page
            ))
        }
    }

    private static func attachScrollTabJs(to controller: WKUserContentController) {
        guard let url = Bundle.main.url(
            forResource: "scrollTab",
            withExtension: "js"
        ) else {
            fatalError("Missing scrollTab.js")
        }

        if let js = try? String(contentsOf: url, encoding: .utf8) {
            controller.addUserScriptIfNeeded(WKUserScript(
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
            controller.addUserScriptIfNeeded(WKUserScript(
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
            controller.addUserScriptIfNeeded(WKUserScript(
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
            controller.addUserScriptIfNeeded(WKUserScript(
                source: outlookJS,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true,
                in: .page
            ))
        }
    }
}

// MARK: - DEBUG
extension WebViewModel {
    public func debugText() {
        print("BEFORE")

        webView?._debugTextVisibleText { str in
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
        webView?._requestActiveNowPlayingSessionInfo {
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
        guard let webView else { return }
        guard self.pid == nil else { return }
        /// `_webProcessIdentifier` is 0 until WebKit launches the page's process.
        /// Keep `pid` nil until then so a later call can record the real one.
        let livePID = webView._webProcessIdentifier
        self.pid = livePID > 0 ? livePID : nil

        let host = webView.url?.host ?? "Unknown"
        let pidString = pid.map(String.init) ?? "NIL"

        AppLogging[.webModel].log(
            "Host: \(host) PID: \(pidString)"
        )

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
                if Task.isCancelled { return }
                guard let self else { return }
                guard let pid = await pid else { continue }

                let mem = getMemory(for: pid)
                let (threadCount, cpu) = getCPUUsage(for: pid)

                await MainActor.run { [weak self] in
                    guard let self, self.pid == pid else { return }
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
        guard let webView else { return }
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

            Task { @MainActor in
                // Check that origin hasn't navigated away during evaluation (allows SPA route changes within domain)
                guard Self.originIdentifier(for: webView.url) == targetOrigin else { return }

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
        guard let webView else { return }
        kvoTokens.append(
            webView.observe(\.url, options: [.initial, .new]) { [weak self] observedWebView, change in
                guard let self else { return }
                let url = change.newValue ?? nil

                Task { @MainActor in
                    /// This Task runs later, so the web view may have been hibernated
                    /// or replaced by then. Ignore stale updates, otherwise they wipe
                    /// the `currentURL` set by `loadFaviconWithoutOpening`.
                    guard self.webView === observedWebView else { return }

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
