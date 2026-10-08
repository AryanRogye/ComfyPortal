//
//  LocalShortcuts+Defaults.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/5/26.
//

import LocalShortcuts

extension LocalShortcuts.Name {
    static let newTab = LocalShortcuts.Name(
        "NewTab", .init(
            modifier: [.command],
            keys: [.t]
        )
    )
    static let closeTab = LocalShortcuts.Name(
        "CloseTab", .init(
            modifier: [.command],
            keys: [.w]
        )
    )
    static let toggleTabs = LocalShortcuts.Name(
        "ToggleTabs", .init(
            modifier: [.command],
            keys: [.s]
        )
    )
    static let reload = LocalShortcuts.Name(
        "Reload", .init(
            modifier: [.command],
            keys: [.r]
        )
    )
}
