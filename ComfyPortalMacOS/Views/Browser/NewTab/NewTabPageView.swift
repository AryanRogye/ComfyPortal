//
//  NewTabPageView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/29/26.
//

import SwiftUI
import Defaults

/// ComfyPortal's native landing page, shown over a tab while
/// `WebViewModel.isShowingNewTabPage` is true.
///
/// Submitting the field calls `tab.loadURL(_:)`, which clears
/// `isShowingNewTabPage` and the page goes away.
///
/// Example:
///     Press `+`, type `github.com`, press Return -> the tab loads GitHub.
struct NewTabPageView: View {
    @Bindable var tabManager: TabManager
    @Bindable var tab: WebViewModel
    let faviconService: FaviconService

    @State private var query: String = ""
    @State private var searchSuggestions: [SearchSuggestion] = []
    @State private var highlightedSuggestionID: SearchSuggestion.ID?
    @FocusState private var isQueryFieldFocused: Bool

    @Default(.searchEngine)
    private var searchEngine

    var body: some View {
        VStack(spacing: 28) {
            Spacer(minLength: 0)

            VStack(spacing: 6) {
                Text("ComfyPortal")
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)

                if tab.isPrivate {
                    Label("Private Tab", systemImage: "eye.slash")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            queryField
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

            NewTabConnectorUpdatesSection()

            Spacer(minLength: 0)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: 620)
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        /// clicking empty space puts focus back in the field
        .contentShape(Rectangle())
        .onTapGesture {
            isQueryFieldFocused = true
        }
        .onAppear {
            isQueryFieldFocused = true
        }
        /// when the top search bar takes focus, stop showing our suggestions
        .onChange(of: tab.isSearchFocused) { _, focused in
            if focused {
                clearSearchSuggestions()
            }
        }
    }

    // MARK: - Query Field
    private var queryField: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.secondary)

            TextField(
                "",
                text: $query,
                prompt: Text("Search \(searchEngine.rawValue) or type a URL")
            )
            .textFieldStyle(.plain)
            .font(.system(size: 17))
            .focused($isQueryFieldFocused)
            .accessibilityIdentifier("newTabPageSearchField")
            .onChange(of: query) { _, newValue in
                guard isQueryFieldFocused, !newValue.isEmpty else {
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
        .padding(.horizontal, 18)
        .frame(height: 52)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(nsColor: .controlBackgroundColor))
                .shadow(color: .black.opacity(isQueryFieldFocused ? 0.12 : 0.06), radius: 14, y: 6)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .stroke(.primary.opacity(isQueryFieldFocused ? 0.18 : 0.08), lineWidth: 1)
        }
        .animation(.smooth(duration: 0.2), value: isQueryFieldFocused)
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

// MARK: - Connector Updates
/// Reserved space for future connector updates (mail, calendar, etc).
/// Only an empty state for now; the final layout is still TBD.
private struct NewTabConnectorUpdatesSection: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Updates")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)

            HStack(spacing: 10) {
                Image(systemName: "square.stack.3d.up")
                    .font(.system(size: 15))
                    .foregroundStyle(.tertiary)

                Text("Updates from your connected apps will show up here.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 0)
            }
            .padding(14)
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(.primary.opacity(0.08), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
