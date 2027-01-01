//
//  AppDelegate.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import AppKit
import WebKit
import LoggingCore
import os
#if canImport(MCPKit)
import MCPKit
#endif

class AppDelegate: NSObject, NSApplicationDelegate {

    var appCoordinator: AppCoordinator?
    public let shortcuts = Shortcuts()
    public let profileManager = ProfileManager()

    public var tabManager: TabManager {
        profileManager.activeTabManager
    }

    public let faviconService = FaviconService()
    public let comfyPortalVM = ComfyPortalViewModel()
    public let passwordManager = PasswordManager()
    public let blockedStatsStore = BlockStatsStore()
    public let webDownloadManager = WebDownloadManager()
    public let updateController = UpdateController()
    public let defaultsManager = DefaultsManager()

#if canImport(MCPKit)
    public lazy var mcpManager = MCPManager(
        serverName: "ComfyPortalMCP",
        serverVersion: "1.0.0",
        instructions:
        """
        # ComfyPortalMCP controls the user's browser.

        Open new tabs in the background by default so you don't interrupt the
        user. Use a foreground tab only if they want to watch or need to sign in.

        Before using a tab that was already open, check `isHibernated` in `ListTabs`.
        A hibernated tab has no page loaded, so reading or clicking in it won't work.
        If it is True, call `WakeTabFromHibernation` first.

        Before reading or interacting with a background tab, you MUST call
        `BeginBackgroundTabWork` on it, after waking it if needed. Without this, the webview may be throttled
        or suspended, so pages can load incompletely and actions can fail.
        """,
        bearerKeychainTokenServiceName: "ComfyPortal.MCP",
        tools: [
            .focusTab, .typeIntoElement, .runJavascript, .getElementsOnTab,
            .clickElementIdOnTab, .listTabs, .createNewTab, .imageForTab,
            .scrollTab, .closeTab, .dropFileIntoElement,
            .beginBackgroundTabWork, .endBackgroundTabWork,
            .isTypingIntoConsoleEnabled, .getConsoleLogs, .typeIntoConsole,
            .isNetworkInspectionEnabled, .getNetworkRequests, .wakeTabFromHibernation
        ]
    )
#else
    public let mcpManager = MCPManager()
#endif
    public let whatsNewManager = WhatsNewManager()
    public let analyticsManager = AnalyticsManager()

    private var analyticsTimer: Timer?

    override init() {
        setenv("FAVICON_FINDER_IGNORE_INFO_PRINTS", "1", 1)
        setenv("FAVICON_FINDER_IGNORE_ERROR_PRINTS", "1", 1)
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: AppKit.Notification) {
        guard !ProcessInfo.isSwiftUIPreview else { return }

        // Start bundled XPC services before opening settings or restoring tabs
        // can load the system WebKit through AuthenticationServices.
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let bootstrap = WKWebView(frame: .zero, configuration: configuration)
        bootstrap.evaluateJavaScript("1") { [bootstrap] _, _ in
            bootstrap.stopLoading()
        }

        /// Analytics Timer If Enabled By User
        analyticsManager.markAnalytics()
        let analyticsTimer = Timer(timeInterval: 60 * 60, repeats: true) { [weak analyticsManager] _ in
            // The timer is installed on the main run loop below.
            MainActor.assumeIsolated {
                analyticsManager?.markAnalytics()
            }
        }
        analyticsTimer.tolerance = 60
        RunLoop.main.add(analyticsTimer, forMode: .common)
        self.analyticsTimer = analyticsTimer

        AppLogging[.startup].log("[AppDelegate]: applicationDidFinishLaunching")
        AppAppearanceManager.shared.updateAppearance()

        // URL delivery may have already created the coordinator during launch.
        guard appCoordinator == nil else {
            AppLogging[.startup].log("[AppDelegate]: appCoordinator did fail, already exists")
            return
        }

        AppLogging[.startup].log("[AppDelegate]: Before AppCoordinator init")
        appCoordinator = AppCoordinator(
            shortcuts: shortcuts,
            tabManager: tabManager,
            profileManager: profileManager,
            faviconService: faviconService,
            comfyPortalVM: comfyPortalVM,
            passwordManager: passwordManager,
            blockedStatsStore: blockedStatsStore,
            webDownloadManager: webDownloadManager,
            mcpManager: mcpManager,
            analyticsManager: analyticsManager,
            whatsNewManager: whatsNewManager,
            updateController: updateController,
            defaultsManager: defaultsManager
        )
        AppLogging[.startup].log("[AppDelegate]: Created AppCoordinator")
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        AppLogging[.startup].log("[AppDelegate]: applicationShouldHandleReopen hasVisibleWindows: \(hasVisibleWindows)")

        /// hasVisibleWindows is always set to true
        if let appCoordinator {
            AppLogging[.startup].log("[AppDelegate]: reopening main window")
            appCoordinator.reopenMainWindow()
        } else {
            AppLogging[.startup].log("[AppDelegate]: creating AppCoordinator")
            appCoordinator = AppCoordinator(
                shortcuts: shortcuts,
                tabManager: tabManager,
                profileManager: profileManager,
                faviconService: faviconService,
                comfyPortalVM: comfyPortalVM,
                passwordManager: passwordManager,
                blockedStatsStore: blockedStatsStore,
                webDownloadManager: webDownloadManager,
                mcpManager: mcpManager,
                analyticsManager: analyticsManager,
                whatsNewManager: whatsNewManager,
                updateController: updateController,
                defaultsManager: defaultsManager
            )
        }
        return true
    }

    public func applicationDidBecomeActive(_ notification: AppKit.Notification) {
        guard !ProcessInfo.isSwiftUIPreview else { return }
        analyticsManager.markAnalytics()
    }

    public func applicationWillTerminate(_ notification: AppKit.Notification) {
        analyticsTimer?.invalidate()
        analyticsTimer = nil
    }

    public func openUrl(_ url: URL) {
        if appCoordinator == nil {
            appCoordinator = AppCoordinator(
                shortcuts: shortcuts,
                tabManager: tabManager,
                profileManager: profileManager,
                faviconService: faviconService,
                comfyPortalVM: comfyPortalVM,
                passwordManager: passwordManager,
                blockedStatsStore: blockedStatsStore,
                webDownloadManager: webDownloadManager,
                mcpManager: mcpManager,
                analyticsManager: analyticsManager,
                whatsNewManager: whatsNewManager,
                updateController: updateController,
                defaultsManager: defaultsManager,
                thenLoad: url
            )
        } else {
            appCoordinator?.open(url)
        }
    }

    func application(
        _ application: NSApplication,
        open urls: [URL]
    ) {
        AppLogging[.startup].log("[AppDelegate]: application open url[URL]")
        for url in urls {
            guard url.scheme == "http" || url.scheme == "https" else {
                continue
            }

            if appCoordinator == nil {
                appCoordinator = .init(
                    shortcuts: shortcuts,
                    tabManager: tabManager,
                    profileManager: profileManager,
                    faviconService: faviconService,
                    comfyPortalVM: comfyPortalVM,
                    passwordManager: passwordManager,
                    blockedStatsStore: blockedStatsStore,
                    webDownloadManager: webDownloadManager,
                    mcpManager: mcpManager,
                    analyticsManager: analyticsManager,
                    whatsNewManager: whatsNewManager,
                    updateController: updateController,
                    defaultsManager: defaultsManager,
                    thenLoad: url
                )
            } else {
                appCoordinator?.open(url)
            }
        }
    }

    func applicationShouldTerminate(
        _ sender: NSApplication
    ) -> NSApplication.TerminateReply {

        AppLogging[.startup].log("[AppDelegate]: applicationShouldTerminate")

        appCoordinator?.reopenMainWindow()

        func saveTabsAndClose() {
            self.appCoordinator?.saveTabs()
            sender.reply(toApplicationShouldTerminate: true)
        }

        if defaultsManager.warnBeforeQuitting {
            /// we set the onQuitApp to terminate the app
            comfyPortalVM.onQuitApp = { [weak self] in
                guard let self else {
                    sender.reply(toApplicationShouldTerminate: false)
                    return
                }


                #if canImport(MCPKit)
                self.mcpManager.stopServer { [weak self] in
                    DispatchQueue.main.async {
                        saveTabsAndClose()
                    }
                }
                #else
                saveTabsAndClose()
                #endif
            }
            /// we set the cancel quit
            comfyPortalVM.onCancelQuit = {
                sender.reply(toApplicationShouldTerminate: false)
            }

            /// set to show the UI
            comfyPortalVM.isRequestingQuit = true

            return .terminateLater
        } else {
            #if canImport(MCPKit)
            self.mcpManager.stopServer { [weak self] in
                DispatchQueue.main.async {
                    saveTabsAndClose()
                }
            }
            return .terminateLater
            #else
            self.appCoordinator?.saveTabs()
            return .terminateNow
            #endif
        }
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        self.appCoordinator?.saveTabs()
        self.appCoordinator?.closeWindow()
        AppLogging[.lifecycle].log("[AppDelegate] applicationShouldTerminateAfterLastWindowClosed called saveTabs and closeWindow")
        return false
    }
}
