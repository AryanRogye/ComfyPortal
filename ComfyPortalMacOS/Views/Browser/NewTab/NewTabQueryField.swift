//
//  NewTabQueryField.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/29/26.
//

import SwiftUI
import Defaults

struct NewTabQueryField: View {

    @Bindable var tabManager: TabManager
    @Bindable var tab: WebViewModel
    let faviconService: FaviconService
    var isQueryFieldFocused: FocusState<Bool>.Binding
    let background: Color

    @Default(.searchEngine)
    private var searchEngine

    @State private var query: String = ""
    @State private var searchSuggestions: [SearchSuggestion] = []
    @State private var highlightedSuggestionID: SearchSuggestion.ID?

    var body: some View {
        HStack(spacing: 12) {
            searchIcon

            textfield
        }
        .padding(.horizontal, 18)
        .frame(height: 52)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(background)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .stroke(.primary.opacity(isQueryFieldFocused.wrappedValue ? 0.18 : 0.08), lineWidth: 1)
        }
        .animation(.smooth(duration: 0.2), value: isQueryFieldFocused.wrappedValue)
        /// Suggestions float over the content below so the layout does not jump
        .overlay(alignment: .top) {
            if !searchSuggestions.isEmpty {
                FloatingOverlayPanel(
                    overlayHeight: min(20 + CGFloat(searchSuggestions.count) * 48, 308)
                ) {
                    SearchSuggestionsList(
                        faviconService: faviconService,
                        suggestions: searchSuggestions,
                        highlightedID: highlightedSuggestionID
                    ) { suggestion in
                        selectSuggestion(suggestion)
                    }
                }
                .padding(.top, 60)
            }
        }
        .zIndex(1)
        /// when the top search bar takes focus, stop showing our suggestions
        .onChange(of: tab.isSearchFocused) { _, focused in
            if focused {
                clearSearchSuggestions()
            }
        }
    }

    private var searchIcon: some View {
        Image(systemName: "magnifyingglass")
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(.secondary)
    }

    private var textfield: some View {
        TextField(
            "",
            text: $query,
            prompt: Text("Search \(searchEngine.rawValue) or type a URL")
        )
        .textFieldStyle(.plain)
        .font(.system(size: 17))
        .focused(isQueryFieldFocused)
        .accessibilityIdentifier("newTabPageSearchField")
        .onChange(of: query) { _, newValue in
            guard isQueryFieldFocused.wrappedValue, !newValue.isEmpty else {
                clearSearchSuggestions()
                return
            }
            searchSuggestions = tabManager.services.searchCoordinator.suggestions(
                for: newValue,
                with: tab.searchEngine,
                tabs: tabManager.tabs
            )
            highlightedSuggestionID = nil
        }
        .onSubmit {
            if let highlightedSuggestionID,
               let suggestion = searchSuggestions.first(where: { $0.id == highlightedSuggestionID }) {
                selectSuggestion(suggestion)
                return
            }
            if query.isEmpty { return }
            clearSearchSuggestions()
            tab.loadURL(query)
        }
        .onKeyPress(.downArrow) {
            moveSuggestionHighlight(by: 1)
            return .handled
        }
        .onKeyPress(.upArrow) {
            moveSuggestionHighlight(by: -1)
            return .handled
        }
        .onKeyPress(.escape) {
            if searchSuggestions.isEmpty {
                query = ""
            } else {
                clearSearchSuggestions()
            }
            return .handled
        }
    }

    private func selectSuggestion(_ suggestion: SearchSuggestion) {
        guard let url = suggestion.url else { return }
        clearSearchSuggestions()
        tab.loadURL(url)
    }

    private func clearSearchSuggestions() {
        searchSuggestions = []
        highlightedSuggestionID = nil
    }

    /// Moves the highlighted suggestion and wraps at both ends,
    /// same behavior as the top search bar.
    ///
    /// Example: Down on the last suggestion highlights the first one.
    private func moveSuggestionHighlight(by direction: Int) {
        guard !searchSuggestions.isEmpty else { return }

        let nextIndex: Int
        if let currentIndex = searchSuggestions.firstIndex(where: { $0.id == highlightedSuggestionID }) {
            nextIndex = (currentIndex + direction + searchSuggestions.count) % searchSuggestions.count
        } else {
            nextIndex = direction > 0 ? 0 : searchSuggestions.count - 1
        }

        highlightedSuggestionID = searchSuggestions[nextIndex].id
    }
}
