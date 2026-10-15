//
//  ComfyPortalViewModel.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/5/26.
//

import Foundation

@Observable
@MainActor
final class ComfyPortalViewModel {
    var isTabBarShowing = true
    var isSearchFieldFocused: Bool = false
    var isRequestingQuit: Bool = false
}
