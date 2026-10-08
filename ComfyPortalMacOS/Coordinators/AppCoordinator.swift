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

    let shortcuts = Shortcuts()
    let tabManager = TabManager()
    let faviconService = FaviconService()
    let comfyPortalVM = ComfyPortalViewModel()

    let windowCoordinator = WindowCoordinator()

    let windowID = UUID().uuidString

    init(thenLoad url: URL) {
        openApp()
        registerShortcuts()
        open(url)
    }

    init() {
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
                faviconService: faviconService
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
