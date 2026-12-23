//
//  NewTabQueryField.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/29/26.
//

import SwiftUI
import Defaults
import SearchAutoComplete

private extension View {
    @ViewBuilder
    func backgroundView(
        color: Color,
        isFocused: Bool
    ) -> some View {
        if #available(macOS 26.0, *) {
            self
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
        } else {
            self
                .background {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(color)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(.primary.opacity(isFocused ? 0.18 : 0.08), lineWidth: 1)
                }
        }
    }
}

struct NewTabQueryField: View {

    @Environment(\.colorScheme) private var colorScheme
    @Bindable var tabManager: TabManager
    @Bindable var comfyPortalVM: ComfyPortalViewModel
    @Bindable var tab: WebViewModel
    let faviconService: FaviconService
    var isQueryFieldFocused: FocusState<Bool>.Binding
    let background: Color

    @Default(.searchEngine)
    private var searchEngine

    @State private var query: String = ""
    @State private var searchSuggestions: [SearchSuggestion] = []
    @State private var highlightedSuggestionID: SearchSuggestion.ID?

    private var searchSuggestionsForegroundStyle: Color {
        switch colorScheme {
        case .light:
                .black
        default:
                .white
        }
    }

    var body: some View {
        VStack {
            HStack(spacing: 12) {
                searchIcon

                textfield
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .frame(minHeight: 52)
            .layoutPriority(1)

            if !searchSuggestions.isEmpty {
                VStack(spacing: 0) {
                    SearchSuggestionsList(
                        faviconService: faviconService,
                        suggestions: searchSuggestions,
                        highlightedID: highlightedSuggestionID,
                        foregroundStyle: searchSuggestionsForegroundStyle
                    ) { suggestion in
                        selectSuggestion(suggestion)
                    }
                }
                .frame(
                    minHeight: 0,
                    maxHeight: min(
                        238,
                        SearchSuggestionCollectionView.documentHeight(for: searchSuggestions.count)
                    )
                )
                .layoutPriority(-1)
            }

            NewTabQuerySearchControls(
                query: query,
                isQueryFieldFocused: isQueryFieldFocused,
                onSubmit: submit
            )
            .layoutPriority(1)
        }
        .backgroundView(color: background, isFocused: isQueryFieldFocused.wrappedValue)
        .animation(.smooth(duration: 0.2), value: isQueryFieldFocused.wrappedValue)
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
            prompt: Text("Search \(searchEngine.rawValue) or type a URL"),
            axis: .vertical
        )
        .lineLimit(1...5)
        .textFieldStyle(.plain)
        .font(.system(size: 17))
        .focused(isQueryFieldFocused)
        .accessibilityIdentifier("newTabPageSearchField")
        .onChange(of: query) { _, newValue in
            guard isQueryFieldFocused.wrappedValue, !newValue.isEmpty else {
                clearSearchSuggestions()
                return
            }
            tabManager.services.searchCoordinator.suggestions(
                for: newValue,
                with: tab.searchEngine,
                tabs: tabManager.tabs,
                isPrivate: tab.isPrivate,
                completion: { suggestions in
                    self.searchSuggestions = suggestions
                }
            )
            highlightedSuggestionID = nil
        }
        .onSubmit {
            submit()
        }
        .onKeyPress(.rightArrow) {
            acceptSelectionIfPossible()
            return .handled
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
        .background {
            Button("") { submit(openInNewTab: true) }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!isQueryFieldFocused.wrappedValue)
                .opacity(0)
                .accessibilityHidden(true)
        }
    }

    private func submit(openInNewTab: Bool = false) {
        if let highlightedSuggestionID,
           let suggestion = searchSuggestions.first(where: { $0.id == highlightedSuggestionID }) {
            selectSuggestion(suggestion)
            return
        }
        if query.isEmpty { return }
        clearSearchSuggestions()

        if openInNewTab {
            tabManager.addTab(switchTo: true, loadingSearch: query)
        } else {
            tab.loadURL(query)
        }
    }

    private func selectSuggestion(_ suggestion: SearchSuggestion) {
        switch suggestion.kind {
        case .search:
            tab.isSearchFocused = false
            tab.loadURL(suggestion.title)
        case .calculator, .timeZone:
            NSPasteboard.general.clearContents()
            guard NSPasteboard.general.setString(suggestion.title, forType: .string) else { return }
            withAnimation(.spring(duration: 0.48, bounce: 0.22)) {
                comfyPortalVM.copiedResult = (UUID(), suggestion.title)
            }
            return
        case .history, .openTab:
            guard let url = suggestion.url else { return }
            tab.isSearchFocused = false
            tab.loadURL(url)
            return
        }

    }

    private func clearSearchSuggestions() {
        searchSuggestions = []
        highlightedSuggestionID = nil
    }

    private func acceptSelectionIfPossible() {
        guard !searchSuggestions.isEmpty else { return }

        guard let currentIndex = searchSuggestions.firstIndex(
            where: { $0.id == highlightedSuggestionID}
        ) else {
            return
        }

        switch searchSuggestions[currentIndex].kind {
        case .calculator:
            self.query = searchSuggestions[currentIndex].title
        case .history:
            self.query = searchSuggestions[currentIndex].url?.absoluteString ?? self.query
        case .openTab:
            self.query = searchSuggestions[currentIndex].url?.absoluteString ?? self.query
        case .search:
            self.query = searchSuggestions[currentIndex].title
        case .timeZone:
            return
        }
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

private struct NewTabQuerySearchControls: View {

    let query: String
    var isQueryFieldFocused: FocusState<Bool>.Binding
    let onSubmit: (Bool) -> Void

    var body: some View {
        HStack {
            Spacer()

            Button {
                onSubmit(false)
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(query.isEmpty ? .secondary : .primary)
                    .fontWeight(.semibold)
                    .opacity(query.isEmpty ? 0.4 : 1)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(query.isEmpty)
            .animation(.smooth(duration: 0.2), value: query.isEmpty)
            .accessibilityLabel("Search")
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 14)
        .contentShape(.rect)
        .onTapGesture {
            isQueryFieldFocused.wrappedValue = true
        }
    }
}
