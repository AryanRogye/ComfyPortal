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
    #endif
}
