//
//  AppCoordinator.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import AppKit
import Foundation
import SwiftUI

@MainActor
class AppCoordinator {

    private let shortcuts : Shortcuts
    private let tabManager : TabManager
    private let faviconService : FaviconService
    private let comfyPortalVM : ComfyPortalViewModel
    private let passwordManager : PasswordManager
    private let blockedStatsStore: BlockStatsStore

    private let windowCoordinator = WindowCoordinator()

    let windowID = UUID().uuidString

    init(
        shortcuts : Shortcuts,
        tabManager : TabManager,
        faviconService : FaviconService,
        comfyPortalVM : ComfyPortalViewModel,
        passwordManager : PasswordManager,
        blockedStatsStore: BlockStatsStore,
        thenLoad url: URL
    ) {
        self.shortcuts = shortcuts
        self.tabManager = tabManager
        self.faviconService = faviconService
        self.comfyPortalVM = comfyPortalVM
        self.passwordManager = passwordManager
        self.blockedStatsStore = blockedStatsStore
        disableTracking()
        openApp()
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
    ) {
        self.shortcuts = shortcuts
        self.tabManager = tabManager
        self.faviconService = faviconService
        self.comfyPortalVM = comfyPortalVM
        self.passwordManager = passwordManager
        self.blockedStatsStore = blockedStatsStore
        disableTracking()
        openApp()
        registerShortcuts()
    }

    public func open(_ url: URL) {
        tabManager.loadUrlOnLaunch(url)
    }

    public func saveTabs() {
        tabManager.saveTabs()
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

    private func disableTracking() {
        WebViewModel.setTrackingPreventionEnabled(true)
    }

    private func openApp() {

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
                blockStatsStore: blockedStatsStore
            ).environment(windowCoordinator),
            size: size,
            isMiniaturizable: true,
            alwaysActiveFocusedLook: true,
        )

        if let targetScreen {
            let frame = targetScreen.visibleFrame
            window.setFrameOrigin(CGPoint(
                x: frame.midX - window.frame.width / 2,
                y: frame.midY - window.frame.height / 2
            ))
        }

    }

    private func registerShortcuts() {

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
            onToggleTabs: { [weak self] in
                guard let self else { return }
                withAnimation(.snappy(duration: 0.3)) {
                    self.comfyPortalVM.isTabBarShowing.toggle()
                }
            },
            onReload: { [weak self] in
                guard let self else { return }
                tabManager.reloadActiveTab()
            }
        )
    }
}
