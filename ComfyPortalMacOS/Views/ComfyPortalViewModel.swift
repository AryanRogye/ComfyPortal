//
//  ComfyPortalViewModel.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/5/26.
//

import Foundation
import AppKit

@Observable
@MainActor
final class ComfyPortalViewModel {
    private(set) var isTabBarShowing = true
    var isRequestingQuit: Bool = false
    var onTriggeredFeedbackInApp: Bool = false

    var copiedResult: (id: UUID, value: String)?

    var onQuitApp: (() -> Void)?
    var onCancelQuit: (() -> Void)?

    public func toggleTabBar() {
        isTabBarShowing.toggle()
    }

    public func cancelQuit() {
        onCancelQuit?()
        isRequestingQuit = false
    }
    public func quitApp() {
        onQuitApp?()
    }
}
