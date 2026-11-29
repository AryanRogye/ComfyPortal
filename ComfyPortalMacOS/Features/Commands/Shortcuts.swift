//
//  Shortcuts.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/5/26.
//

import AppKit
import LocalShortcuts

final class Shortcuts {

    init() {}

    func register(
        onNewTab: @escaping () -> Void,
        onCloseTab: @escaping () -> Void,
        onReload: @escaping () -> Void,
        onFindInPage: @escaping () -> Void,
        onTabsSwitcher: @escaping () -> Void,
        onTabsSwitcherReleased: @escaping () -> Void,
        onReverseTabSwitcher: @escaping () -> Void,
        onEscapeTabSwitcher: @escaping () -> Void,
        onResetZoom: @escaping () -> Void,
        onZoomIn: @escaping () -> Void,
        onZoomOut: @escaping () -> Void,
        onOpenClosedTab: @escaping () -> Void,
        onCycleLeft: @escaping() -> Void,
        onCycleRight: @escaping() -> Void,
        onReportFeedback: @escaping () -> Void
    ) {
        LocalShortcuts.Name.onKeyDown(for: .tabsSwitcher, consumesEvent: true) {
            onTabsSwitcher()
        }
        LocalShortcuts.Name.onKeyUp(for: .tabsSwitcher) {
            onTabsSwitcherReleased()
        }
        LocalShortcuts.Name.onKeyDown(for: .newTab, consumesEvent: true) {
            onNewTab()
        }
        LocalShortcuts.Name.onKeyDown(for: .closeTab, consumesEvent: true) {
            onCloseTab()
        }
        LocalShortcuts.Name.onKeyDown(for: .reload) {
            onReload()
        }
        LocalShortcuts.Name.onKeyDown(for: .findInPage, consumesEvent: true) {
            onFindInPage()
        }
        LocalShortcuts.Name.onKeyDown(for: .resetZoom) {
            onResetZoom()
        }
        LocalShortcuts.Name.onKeyDown(for: .zoomIn, consumesEvent: true) {
            onZoomIn()
        }
        LocalShortcuts.Name.onKeyDown(for: .zoomOut, consumesEvent: true) {
            onZoomOut()
        }
        LocalShortcuts.Name.onKeyDown(for: .openClosedTab) {
            onOpenClosedTab()
        }
        LocalShortcuts.Name.onKeyDown(for: .cycleLeft) {
            onCycleLeft()
        }
        LocalShortcuts.Name.onKeyDown(for: .cycleRight) {
            onCycleRight()
        }
        LocalShortcuts.Name.onKeyDown(for: .escapeTabSwitcher, consumesEvent: true, allowsRepeat: false) {
            onEscapeTabSwitcher()
        }
        LocalShortcuts.Name.onKeyDown(for: .reverseTabSwitcher, consumesEvent: true, allowsRepeat: false) {
            onReverseTabSwitcher()
        }
        LocalShortcuts.Name.onKeyDown(for: .reportFeedback) {
            onReportFeedback()
        }
    }
}
