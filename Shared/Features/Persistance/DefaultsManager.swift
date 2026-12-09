//
//  DefaultsManager.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/7/26.
//

import Defaults
import Foundation

@Observable
@MainActor
final class DefaultsManager {
    #if DEBUG
    var showTopBarBorder: Bool = Defaults[.showTopBarBorder] {
        didSet {
            Defaults[.showTopBarBorder] = showTopBarBorder
        }
    }
    #endif

    #if os(macOS)

    var seenOnboarding: Bool = Defaults[.seenOnboarding] {
        didSet {
            Defaults[.seenOnboarding] = seenOnboarding
        }
    }
    var darkModeTabBorderOpacity: CGFloat = Defaults[.darkModeTabBorderOpacity] {
        didSet {
            Defaults[.darkModeTabBorderOpacity] = darkModeTabBorderOpacity
        }
    }
    var lightModeTabBorderOpacity: CGFloat = Defaults[.lightModeTabBorderOpacity] {
        didSet {
            Defaults[.lightModeTabBorderOpacity] = lightModeTabBorderOpacity
        }
    }
    var warnBeforeQuitting: Bool = Defaults[.warnBeforeQuitting] {
        didSet {
            Defaults[.warnBeforeQuitting] = warnBeforeQuitting
        }
    }
    var enableFeedbackInApp: Bool = Defaults[.enableFeedbackInApp] {
        didSet {
            Defaults[.enableFeedbackInApp] = enableFeedbackInApp
        }
    }
    var isInactiveTabBackgroundVisible: Bool = Defaults[.isInactiveTabBackgroundVisible] {
        didSet {
            Defaults[.isInactiveTabBackgroundVisible] = isInactiveTabBackgroundVisible
        }
    }
    var tabHoverTime: TabHoverTime = Defaults[.tabHoverTime] {
        didSet {
            Defaults[.tabHoverTime] = tabHoverTime
        }
    }
    var showHoverPreviewProcessDetails: Bool = Defaults[.showHoverPreviewProcessDetails] {
        didSet {
            Defaults[.showHoverPreviewProcessDetails] = showHoverPreviewProcessDetails
        }
    }
    #if DEBUG
    var showLogsOnWindow: Bool = Defaults[.showLogsOnWindow] {
        didSet {
            Defaults[.showLogsOnWindow] = showLogsOnWindow
        }
    }
    #endif
    #endif
}
