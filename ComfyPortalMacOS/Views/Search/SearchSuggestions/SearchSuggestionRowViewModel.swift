//
//  SearchSuggestionRowViewModel.swift
//  ComfyBrowser
//
//  Created by Aryan Rogye on 5/16/26.
//

import Foundation
import SwiftUI
import SearchAutoComplete

@Observable
@MainActor
final class SearchSuggestionRowViewModel {
    var isHovering = false
    var isHighlighted = false
    var faviconService: FaviconService
    var suggestion : SearchSuggestion
    let foregroundStlye: Color
    let secondaryStyle: Color

    init(
        faviconService: FaviconService,
        suggestion: SearchSuggestion,
        foregroundStlye: Color,
        secondaryStyle: Color
    ) {
        self.faviconService = faviconService
        self.suggestion = suggestion
        self.foregroundStlye = foregroundStlye
        self.secondaryStyle = secondaryStyle
    }
}
