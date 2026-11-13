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
    private let defaultsManager: DefaultsManager
    private let updateController: UpdateController
    private let windowCoordinator = WindowCoordinator()

    var windowID = UUID().uuidString
    var window: NSWindow?

    init(
        shortcuts : Shortcuts,
        tabManager : TabManager,
        faviconService : FaviconService,
        comfyPortalVM : ComfyPortalViewModel,
        passwordManager : PasswordManager,
        blockedStatsStore: BlockStatsStore,
        webDownloadManager: WebDownloadManager,
        mcpManager: MCPManager,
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
        self.defaultsManager = defaultsManager
        self.updateController = updateController
        AppLogging[.startup].log("[AppCoordinator]: Assigned Member Variables")
        disableTracking()
        openApp()
        assignMCPClosures()
        registerShortcuts()
        open(url)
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
        AppLogging[.startup].log("[AppCoordinator]: Assigned Member Variables")
        disableTracking()
        openApp()
        assignMCPClosures()
        registerShortcuts()
    }

    public func open(_ url: URL) {
        tabManager.loadUrlOnLaunch(url)
        window?.makeKeyAndOrderFront(nil)
    }

    public func saveTabs() {
        tabManager.saveTabs()
    }

    func reopenMainWindow() {
        openApp()
        window?.makeKeyAndOrderFront(nil)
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

    /// Disable Tracking seems to not work in a release build
    private func disableTracking() {
//        AppLogging.startupLog.log("[AppCoordinator]: Disabling WebView Tracking")
//        WebViewModel.setTrackingPreventionEnabled(true)
//        AppLogging.startupLog.log("[AppCoordinator]: WebView Tracking Disabled")
    }

    func closeWindow() {
        self.windowCoordinator.closeWindow(id: windowID)
    }

    private func openApp() {
        AppLogging[.startup].log("[AppCoordinator]: Opening App Window")
        let targetScreen = AppCoordinator.screenUnderMouse() ?? NSScreen.main

        let size: NSSize
        if let targetScreen {
            size = .init(width: targetScreen.visibleFrame.width - 100, height: targetScreen.visibleFrame.height - 100)
        } else {
            size = .init(width: 500, height: 500)
        }

        let window = windowCoordinator.showWindow(
            id: windowID,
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
            ),
            size: size,
            isMiniaturizable: true,
            alwaysActiveFocusedLook: true,
            onClose: { [weak self] in
                guard let self else { return }
                AppLogging[.lifecycle].log("Close Window: \(windowID) Saving Tabs")
                self.saveTabs()
                self.windowID = UUID().uuidString
            }
        )
        window.makeFirstResponder(window.contentView)
        AppLogging[.startup].log("[AppCoordinator]: Showed Window")

        if let targetScreen {
            let frame = targetScreen.visibleFrame
            window.setFrameOrigin(CGPoint(
                x: frame.midX - window.frame.width / 2,
                y: frame.midY - window.frame.height / 2
            ))
        }
        self.window = window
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
        mcpManager.getElementsOnPage = { [weak self] in
            guard let self else { return nil }
            return try await tabManager.getElementsOnFocusedPage()
        }
        mcpManager.focusElementOnPage = { [weak self] id in
            guard let self else { return false }
            return await tabManager.clickElement(id: id)
        }
        mcpManager.runJavascript = { [weak self] javascript in
            guard let self else { return nil }
            return try await tabManager.runJavascript(javascript: javascript)
        }
        mcpManager.typeIntoElement = { [weak self] mcpId, text, clearFirst, pressEnter in
            guard let self else { return nil }
            return try await tabManager.typeTextIntoInput(mcpId: mcpId, text: text, clearFirst: clearFirst, pressEnter: pressEnter)
        }
        mcpManager.onSearchNewTab = { [weak self] search in
            guard let self else { return false }
            return tabManager.addTab(switchTo: true, loadingSearch: search) != nil
        }
        mcpManager.screenshotForTabID = { [weak self] id in
            guard let self else { return nil }
            return await tabManager.getScreenshotFor(tabID: id)
        }
        mcpManager.scrollFocusedTab = { [weak self] direction, amount in
            guard let self else { return nil }
            return try await tabManager.scrollCurrentTab(direction: direction, amount: amount)
        }
        mcpManager.closeTab = { [weak self] id in
            guard let self else { return }
            return try tabManager.closeRegularTabMCP(id)
        }
    }

    private func registerShortcuts() {
        AppLogging[.startup].log("[AppCoordinator]: Registering Shortcut")
        shortcuts.register(
            onNewTab: { [weak self] in
                guard let self else { return }
                tabManager.addTab(switchTo: true)
                comfyPortalVM.isSearchFieldFocused = true
            },
            onCloseTab: { [weak self] in
                guard let self else { return }
                if tabManager.tabs.count == 1 { return }
                tabManager.closeActiveTab()
            },
            onReload: { [weak self] in
                guard let self else { return }
                tabManager.reloadActiveTab()
            },
            onFindInPage: { [weak self] in
                guard let self else { return }
                tabManager.activeTab?.activateFindOnPage()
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
