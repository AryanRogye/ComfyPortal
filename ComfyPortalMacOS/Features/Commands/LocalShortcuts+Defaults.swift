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
    static let findInPage = LocalShortcuts.Name(
        "FindInPage", .init(
            modifier: [.command],
            keys: [.f]
        )
    )
    static let quitApp = LocalShortcuts.Name(
        "QuitApp", .init(
            modifier: [.command],
            keys: [.q]
        )
    )
    static let tabsSwitcher = LocalShortcuts.Name(
        "TabsSwitcher", .init(
            modifier: [.control],
            keys: [.tab]
        )
    )
    static let reverseTabSwitcher = LocalShortcuts.Name(
        "ReverseTabSwitcher", .init(
            modifier: [.control],
            keys: [.backtick]
        )
    )
    static let escapeTabSwitcher = LocalShortcuts.Name(
        "Escape", .init(
            modifier: [.control],
            keys: [.escape]
        )
    )
    static let resetZoom = LocalShortcuts.Name(
        "ResetZoom", .init(
            modifier: [.command],
            keys: [.zero]
        )
    )
    static let zoomIn = LocalShortcuts.Name(
        "ZoomIn", .init(
            modifier: [.command],
            keys: [.equal]
        )
    )
    static let zoomOut = LocalShortcuts.Name(
        "ZoomOut", .init(
            modifier: [.command],
            keys: [.minus]
        )
    )
    static let openClosedTab = LocalShortcuts.Name(
        "OpenClosedTab", .init(
            modifier: [.command],
            keys: [.z]
        )
    )
    static let cycleLeft = LocalShortcuts.Name(
        "CycleLeft", .init(
            modifier: [.command],
            keys: [.leftBracket]
        )
    )
    static let cycleRight = LocalShortcuts.Name(
        "CycleRight", .init(
            modifier: [.command],
            keys: [.rightBracket]
        )
    )
    static let reportFeedback = LocalShortcuts.Name(
        "ReportFeedback", .init(
            modifier: [.command, .shift],
            keys: [.B]
        )
    )
}
