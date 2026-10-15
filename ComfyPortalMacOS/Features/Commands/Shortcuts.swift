//
//  Shortcuts.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/5/26.
//

import LocalShortcuts

final class Shortcuts {
    init() {}

    func register(
        onNewTab: @escaping () -> Void,
        onCloseTab: @escaping () -> Void,
        onToggleTabs: @escaping () -> Void,
        onReload: @escaping () -> Void,
        onFindInPage: @escaping () -> Void,
        onQuitApp: @escaping () -> Void
    ) {
        LocalShortcuts.Name.onKeyDown(for: .newTab, consumesEvent: true) {
            onNewTab()
        }
        LocalShortcuts.Name.onKeyDown(for: .closeTab, consumesEvent: true) {
            onCloseTab()
        }
        LocalShortcuts.Name.onKeyDown(for: .toggleTabs, consumesEvent: true) {
            onToggleTabs()
        }
        LocalShortcuts.Name.onKeyDown(for: .reload) {
            onReload()
        }
        LocalShortcuts.Name.onKeyDown(for: .findInPage, consumesEvent: true) {
            onFindInPage()
        }
        LocalShortcuts.Name.onKeyDown(for: .quitApp, consumesEvent: true) {
            onQuitApp()
        }
    }
}
