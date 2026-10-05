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
        onCloseTab: @escaping () -> Void
    ) {
        LocalShortcuts.Name.onKeyDown(for: .newTab) {
            onNewTab()
        }
        LocalShortcuts.Name.onKeyDown(for: .closeTab, consumesEvent: true) {
            onCloseTab()
        }
    }
}
