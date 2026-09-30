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

    let tabManager = TabManager()
    let faviconService = FaviconService()

    let windowCoordinator = WindowCoordinator()

    let windowID = UUID().uuidString

    init() {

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
            content: ContentView(
                tabManager: tabManager,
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

    public func saveTabs() {
        tabManager.saveTabs()
    }

    /**
     * Grab the screen under the mouse
     */
    public nonisolated static func screenUnderMouse() -> NSScreen? {
        let loc = NSEvent.mouseLocation
        return NSScreen.screens.first {
            NSMouseInRect(loc, $0.frame, false)
        }
    }
}
