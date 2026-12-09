//
//  AppCoordinator.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import AppKit
import Foundation
import SwiftUI
import os

@MainActor
class AppCoordinator {

    private let shortcuts : Shortcuts
    private let tabManager : TabManager
    private let faviconService : FaviconService
    private let comfyPortalVM : ComfyPortalViewModel
    private let passwordManager : PasswordManager
    private let blockedStatsStore: BlockStatsStore
    private let webDownloadManager: WebDownloadManager
    private let mcpManager: MCPManager
    public let whatsNewManager: WhatsNewManager
    private let defaultsManager: DefaultsManager
    private let updateController: UpdateController
    private let windowCoordinator = WindowCoordinator()

    var mainWindowID: UUID?
    lazy var onboardingID = UUID().uuidString
    lazy var onboardingWindow: NSWindow? = nil
    var windows: [UUID: NSWindow] = [:]

    init(
        shortcuts : Shortcuts,
        tabManager : TabManager,
        faviconService : FaviconService,
        comfyPortalVM : ComfyPortalViewModel,
        passwordManager : PasswordManager,
        blockedStatsStore: BlockStatsStore,
        webDownloadManager: WebDownloadManager,
        mcpManager: MCPManager,
        whatsNewManager: WhatsNewManager,
        updateController: UpdateController,
        defaultsManager: DefaultsManager,
        thenLoad url: URL
    ) {
        self.shortcuts = shortcuts
        self.tabManager = tabManager
        self.faviconService = faviconService
        self.comfyPortalVM = comfyPortalVM
        self.passwordManager = passwordManager
        self.blockedStatsStore = blockedStatsStore
        self.webDownloadManager = webDownloadManager
        self.mcpManager = mcpManager
        self.whatsNewManager = whatsNewManager
        self.defaultsManager = defaultsManager
        self.updateController = updateController
        AppLogging[.startup].log("[AppCoordinator]: Assigned Member Variables")

        if !defaultsManager.seenOnboarding {
            onboardingWindow = windowCoordinator.showWindow(
                id: onboardingID,
                title: "ComfyPortal",
                content: OnboardingView(onFinish: { [weak self] in
                    guard let self else { return }
                    onboardingWindow?.close()
                    defaultsManager.seenOnboarding = true
                    startApp()
                    open(url)
                })
                .environment(defaultsManager)
                .environment(mcpManager)
            )
        } else {
            startApp()
            open(url)
        }
    }

    init(
        shortcuts : Shortcuts,
        tabManager : TabManager,
        faviconService : FaviconService,
        comfyPortalVM : ComfyPortalViewModel,
        passwordManager : PasswordManager,
        blockedStatsStore: BlockStatsStore,
        webDownloadManager: WebDownloadManager,
        mcpManager: MCPManager,
        whatsNewManager: WhatsNewManager,
        updateController: UpdateController,
        defaultsManager: DefaultsManager
    ) {
        self.shortcuts = shortcuts
        self.tabManager = tabManager
        self.faviconService = faviconService
        self.comfyPortalVM = comfyPortalVM
        self.passwordManager = passwordManager
        self.blockedStatsStore = blockedStatsStore
        self.webDownloadManager = webDownloadManager
        self.updateController = updateController
        self.defaultsManager = defaultsManager
        self.mcpManager = mcpManager
        self.whatsNewManager = whatsNewManager
        AppLogging[.startup].log("[AppCoordinator]: Assigned Member Variables")

        if !defaultsManager.seenOnboarding {
            onboardingWindow = windowCoordinator.showWindow(
                id: onboardingID,
                title: "ComfyPortal",
                content: OnboardingView(onFinish: { [weak self] in
                    guard let self else { return }
                    onboardingWindow?.close()
                    defaultsManager.seenOnboarding = true
                    startApp()
                })
                .environment(defaultsManager)
                .environment(mcpManager)
            )
        } else {
            startApp()
        }
    }

    private func startApp() {
        openMainApp()
        openWhatsNewIfNeeded()
        assignWebExtensionClosures()
        assignMCPClosures()
        registerShortcuts()
    }

    /// Function Opens a URL
    public func open(_ url: URL) {
        tabManager.loadUrlOnLaunch(url)
        if let mainWindowID, let window = windows[mainWindowID] {
            window.makeKeyAndOrderFront(nil)
        }
    }

    public func saveTabs() {
        tabManager.saveTabs()
    }

    func reopenMainWindow() {
        if let mainWindowID, let window = windows[mainWindowID] {
            window.makeKeyAndOrderFront(nil)
        } else {
            openMainApp()
        }
    }

    /**
     * Grab the screen under the mouse
     */
    private nonisolated static func screenUnderMouse() -> NSScreen? {
        let loc = NSEvent.mouseLocation
        return NSScreen.screens.first {
            NSMouseInRect(loc, $0.frame, false)
        }
    }

#if DEBUG
    public func createTestPasswordPrompt() {
        passwordManager.createTestPasswordPrompt()
    }
#endif

    func closeWindow() {
        for id in Array(windows.keys) {
            self.windowCoordinator.closeWindow(id: id.uuidString)
        }
    }

    private func openMainApp() {
        AppLogging[.startup].log("[AppCoordinator]: Opening Main App Window")
        let (size, targetScreen) = getWindowSize()

        if mainWindowID == nil {
            mainWindowID = UUID()
        }
        let window = createNewWindow(id: mainWindowID!, withSize: size)
        window.makeFirstResponder(window.contentView)
        AppLogging[.startup].log("[AppCoordinator]: Showed Window")

        if let targetScreen {
            let frame = targetScreen.visibleFrame
            window.setFrameOrigin(CGPoint(
                x: frame.midX - window.frame.width / 2,
                y: frame.midY - window.frame.height / 2
            ))
        }
        self.windows[mainWindowID!] = window
    }

    /// Opens another browser window and retains it until it closes.
    func openNewWindow() {
        AppLogging[.startup].log("[AppCoordinator]: Opening App Window")
        let (size, targetScreen) = getWindowSize()

        let id = UUID()
        let window = createNewWindow(id: id, withSize: size)
        window.makeFirstResponder(window.contentView)
        AppLogging[.startup].log("[AppCoordinator]: Showed Window")

        if let targetScreen {
            let frame = targetScreen.visibleFrame
            window.setFrameOrigin(CGPoint(
                x: frame.midX - window.frame.width / 2,
                y: frame.midY - window.frame.height / 2
            ))
        }
        self.windows[id] = window
    }

    private func getWindowSize() -> (NSSize, NSScreen?) {
        let targetScreen = AppCoordinator.screenUnderMouse() ?? NSScreen.main

        let size: NSSize
        if let targetScreen {
            size = .init(width: targetScreen.visibleFrame.width - 100, height: targetScreen.visibleFrame.height - 100)
        } else {
            size = .init(width: 500, height: 500)
        }
        return (size, targetScreen)
    }

    private func createNewWindow(id: UUID, withSize size: NSSize) -> NSWindow {
        let window = windowCoordinator.showWindow(
            id: id.uuidString,
            title: "ComfyPortal",
            content: ComfyPortalRoot(
                tabManager: tabManager,
                comfyPortalVM: comfyPortalVM,
                passwordManager: passwordManager,
                faviconService: faviconService,
                blockStatsStore: blockedStatsStore,
                webDownloadManager: webDownloadManager,
                defaultsManager: defaultsManager,
                updateController: updateController,
                whatsNewManager: whatsNewManager
            ),
            size: size,
            isMiniaturizable: true,
            alwaysActiveFocusedLook: true,
            onClose: { [weak self] in
                guard let self else { return }
                AppLogging[.lifecycle].log("Close Window: \(id.uuidString) Saving Tabs")
                self.saveTabs()
                self.windows.removeValue(forKey: id)
            }
        )
        return window
    }
}

extension AppCoordinator {

    private func openWhatsNewIfNeeded() {
        if whatsNewManager.shouldShowWhatsNew {
            tabManager.addTab(switchTo: true, loadingWhatsNew: true)
        }
    }

    private func assignWebExtensionClosures() {
        WebExtensionHost.shared.onOpenNewTab = { [weak self] url, isActive in
            guard let self else { return nil }
            return self.tabManager.addTab(
                switchTo: isActive,
                ignoreLastAddedTab: true,
                loadingUrl: url
            )?.id
        }
    }

    private func assignMCPClosures() {
        mcpManager.onListTabs = { [weak self] in
            guard let self else { return [] }
            return tabManager.getDescription()
        }
        mcpManager.onFocusTab = { [weak self] id in
            guard let self else { return false }
            return tabManager.focusTab(id)
        }
        mcpManager.getElementsOnTab = { [weak self] tabID in
            guard let self else { return nil }
            return try await tabManager.getElementsOnTab(tabID: tabID)
        }
        mcpManager.clickElementOnTab = { [weak self] tabID, id in
            guard let self else { return false }
            return await tabManager.clickElement(tabID: tabID, id: id)
        }
        mcpManager.runJavascript = { [weak self] tabID, javascript in
            guard let self else { return nil }
            return try await tabManager.runJavascript(tabID: tabID, javascript: javascript)
        }
        mcpManager.typeIntoElement = { [weak self] tabID, mcpId, text, clearFirst, pressEnter in
            guard let self else { return nil }
            return try await tabManager.typeTextIntoInput(tabID: tabID, mcpId: mcpId, text: text, clearFirst: clearFirst, pressEnter: pressEnter)
        }
        mcpManager.onSearchNewTab = { [weak self] search, switchTo in
            guard let self else { return nil }
            return tabManager.addTab(switchTo: switchTo, ignoreLastAddedTab: true, loadingSearch: search)
        }
        mcpManager.screenshotForTabID = { [weak self] id in
            guard let self else { return nil }
            return await tabManager.getScreenshotFor(tabID: id)
        }
        mcpManager.scrollTab = { [weak self] tabID, direction, amount in
            guard let self else { return nil }
            return try await tabManager.scrollTab(tabID: tabID, direction: direction, amount: amount)
        }
        mcpManager.closeTab = { [weak self] id in
            guard let self else { return }
            return try tabManager.closeRegularTabMCP(id)
        }
        mcpManager.onDropFileIntoMCPId = { [weak self] tabID, mcpId, filePath in
            guard let self else { return false }
            return try await tabManager.dropFilePathIntoInput(tabID: tabID, mcpId: mcpId, filePath: filePath)
        }
        mcpManager.onBeginBackgroundTabWork = { [weak self] tabID in
            guard let self else { return }
            try tabManager.beginBackgroundTabWork(tabID: tabID)
        }
        mcpManager.onEndBackgroundTabWork = { [weak self] tabID in
            guard let self else { return }
            try tabManager.endBackgroundTabWork(tabID: tabID)
        }
    }

    private func registerShortcuts() {
        AppLogging[.startup].log("[AppCoordinator]: Registering Shortcut")
        shortcuts.register(
            onNewTab: { [weak self] in
                guard let self else { return }
                tabManager.addTab(switchTo: true)
            },
            onCloseTab: { [weak self] in
                guard let self else { return }
                tabManager.closeActiveTab()
            },
            onReload: { [weak self] in
                guard let self else { return }
                tabManager.reloadActiveTab()
            },
            onFindInPage: { [weak self] in
                guard let self else { return }
                tabManager.activateFindOnPage()
            },
            onTabsSwitcher: { [weak self] in
                guard let self else { return }

                if tabManager.tabSwitcher.isTabSwitcherShown {
                    tabManager.tabSwitcher.nextTabSwitcher()
                    return
                }
                guard !tabManager.tabSwitcher.tabsSwitchedTo.isEmpty else { return }

                tabManager.tabSwitcher.isTabSwitcherShown = true
                tabManager.tabSwitcher.nextTabSwitcher(isFirst: true)

                tabManager.tabSwitcher.loadTabSwitchImageIfNeeded(
                    regularTabs: tabManager.tabs,
                    pinnedTabs: tabManager.pinnedTabs,
                    activeRawTab: tabManager.activeRawTab,
                ) {}
            },
            onTabsSwitcherReleased: { [weak self] in
                guard let self, tabManager.tabSwitcher.isTabSwitcherShown else { return }
                tabManager.applyTabSwitch()
                tabManager.tabSwitcher.isTabSwitcherShown = false
            },
            onReverseTabSwitcher: { [weak self] in
                guard let self else { return }
                guard tabManager.tabSwitcher.isTabSwitcherShown else { return }
                tabManager.tabSwitcher.previousTabSwitcher()
            },
            onEscapeTabSwitcher: { [weak self] in
                guard let self else { return }
                if tabManager.tabSwitcher.isTabSwitcherShown {
                    tabManager.tabSwitcher.isTabSwitcherShown = false
                }
            },
            onResetZoom: { [weak self] in
                guard let self else { return }
                tabManager.resetZoom()
            },
            onZoomIn: { [weak self] in
                guard let self else { return }
                tabManager.zoomCurrentTabIn()
            },
            onZoomOut: { [weak self] in
                guard let self else { return }
                tabManager.zoomCurrentTabOut()
            },
            onOpenClosedTab: { [weak self] in
                guard let self else { return }
                tabManager.openLastClosedTab()
            },
            onCycleLeft: { [weak self] in
                guard let self else { return }
                tabManager.cycleTabLeft()
            },
            onCycleRight: { [weak self] in
                guard let self else { return }
                tabManager.cycleTabRight()
            },
            onReportFeedback: { [weak self] in
                guard let self else { return }
                if defaultsManager.enableFeedbackInApp {
                    /// trigger here
                    comfyPortalVM.onTriggeredFeedbackInApp = true
                }
            }
        )
        AppLogging[.startup].log("[AppCoordinator]: Registering Shortcut Done")
    }

}
