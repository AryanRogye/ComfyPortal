//
//  SearchView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI
import Defaults

struct SearchView: View {

    let height: CGFloat
    @Bindable var tabManager: TabManager
    @Binding var isSearchFieldFocused: Bool
    @Binding var searchSuggestions: [SearchSuggestion]
    @Binding var highlightedSuggestionID: SearchSuggestion.ID?
    var onSelectSuggestion: (SearchSuggestion) -> Void
    var pane: WebViewModel? = nil

    private var target: WebViewModel? {
        pane ?? tabManager.activeTab
    }

    /// While Searching we can call this to get a list
    /// of searchSuggestions (uses users history)
    public func searching(
        _ value: String
    ) -> [SearchSuggestion] {
        guard let target else { return [] }
        return tabManager.services.searchCoordinator.suggestions(
            for: value,
            with: target.searchEngine,
            tabs: tabManager.tabs
        )
    }

    var body: some View {
            HStack {
                SearchViewButton("chevron.left", color: target?.iconColor, size: height) {
                    target?.goBack()
                }
                .disabled(target?.canGoBack != true)

                SearchViewButton("chevron.right", color: target?.iconColor, size: height) {
                    target?.goForward()
                }
                .disabled(target?.canGoForward != true)

                SearchViewButton("arrow.clockwise", color: target?.iconColor, size: height) {
                    target?.reload()
                }

                if let target {
                    SearchTextField(
                        target: target,
                        isSearchFieldFocused: $isSearchFieldFocused,
                        searchSuggestions: $searchSuggestions,
                        highlightedSuggestionID: $highlightedSuggestionID,
                        height: height,
                        onSearching: { str in
                            guard !str.isEmpty else {
                                searchSuggestions = []
                                highlightedSuggestionID = nil
                                return
                            }
                            self.searchSuggestions = self.searching(str)
                            highlightedSuggestionID = nil
                        },
                        onSelectSuggestion: onSelectSuggestion,
                    )
                    .id(target.id)
                }
            }
            .padding(.leading, 8)
            .padding(.trailing)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background {
                let color: Color
                if let target, let nsColor = target.dominantColorInPage {
                    color = Color(nsColor: nsColor)
                } else {
                    color = Color(nsColor: .windowBackgroundColor)
                }
                return UnevenRoundedRectangle(topLeadingRadius: 12, topTrailingRadius: 12)
                    .fill(color)
            }
            .onChange(of: target?.id) {
                isSearchFieldFocused = false
                searchSuggestions = []
                highlightedSuggestionID = nil
            }
    }
}

// MARK: - Textfield
private struct SearchTextField: View {

    @Bindable var target: WebViewModel
    @Binding var isSearchFieldFocused: Bool
    @Binding var searchSuggestions: [SearchSuggestion]
    @Binding var highlightedSuggestionID: SearchSuggestion.ID?
    let height: CGFloat

    let onSearching: (String) -> Void
    let onSelectSuggestion: (SearchSuggestion) -> Void

    var iconColor: Color? {
        target.iconColor ?? nil
    }

    @State private var hoveringOverSearch: Bool = false
    @FocusState private var textFieldFocused: Bool

    @Default(.searchEngine)
    private var searchEngine

    /// TextFieldBackgroundColor is dependent on 2 factors
    /// - `isSearchFieldFocused`:
    ///   - if page is dark -> show darker color
    ///   - if page is light -> show light color
    /// - Not Focused:
    ///   - if page is dark:
    ///     - if hovering -> brighter white
    ///     - not hovering -> lighter white
    ///   - if page is light:
    ///     - if hovering -> darker gray
    ///     - not hovering -> lighter gray
    private var textFieldBackground: Color {
        let isDark = target.dominantColorInPage?.isDark() ?? false

        if isSearchFieldFocused {
            return isDark
            ? Color(nsColor: NSColor(white: 0.10, alpha: 0.90))
            : .white
        }

        if isDark {
            return hoveringOverSearch
            ? .white.opacity(0.2)
            : .white.opacity(0.1)
        } else {
            return hoveringOverSearch
            ? .gray.opacity(0.2)
            : .gray.opacity(0.1)
        }
    }

    private var placeholderColor: Color {
        if let iconColor {
            return iconColor
        } else {
            if textFieldBackground.isDark() {
                return .white
            } else {
                return .black
            }
        }
    }

    private var textColor: Color {
        if let iconColor {
            return iconColor.opacity(0.9)
        } else {
            if textFieldBackground.isDark() {
                return .white
            } else {
                return .black
            }
        }
    }

    var body: some View {
        HStack(alignment: .center) {
            Button(action: {
                isSearchFieldFocused = false
                if let url = target.currentURL?.absoluteString {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(url, forType: .string)
                }
            }) {
                HoverBackground(innerColor: .black.opacity(0.1)) {
                    Image(systemName: "link")
                        .foregroundStyle(iconColor ?? .primary)
                        .padding(3)
                }
            }
            .buttonStyle(.plain)
            .frame(width: 18)

            TextField(
                "",
                text: $target.search,
                prompt: Text("Search with \(searchEngine.rawValue) or enter address")
                    .foregroundStyle(placeholderColor)
            )
            .textFieldStyle(.plain)
            .focused($textFieldFocused)
            .onChange(of: isSearchFieldFocused) { _, focused in
                if textFieldFocused != focused {
                    textFieldFocused = focused
                }
            }
            .onChange(of: textFieldFocused) { _, focused in
                if isSearchFieldFocused != focused {
                    isSearchFieldFocused = focused
                }

                markSearchFieldFocused(focused)

                if !focused {
                    onSearching("")
                }
            }
            .onChange(of: target.search) { _, newValue in
                guard textFieldFocused else { return }
                onSearching(newValue)
            }
            .foregroundStyle(textColor)
            .onSubmit {
                if let highlightedSuggestionID,
                   let suggestion = searchSuggestions.first(where: { $0.id == highlightedSuggestionID }) {
                    onSelectSuggestion(suggestion)
                    return
                }
                if target.search.isEmpty { return }
                search(target.search)
                isSearchFieldFocused = false
            }
            .onKeyPress(.downArrow) {
                moveSelection(1)
                return .handled
            }
            .onKeyPress(.upArrow) {
                moveSelection(-1)
                return .handled
            }
            .onKeyPress(.escape) {
                highlightedSuggestionID = nil
                searchSuggestions = []
                isSearchFieldFocused = false
                return .handled
            }
            .onAppear {
                textFieldFocused = isSearchFieldFocused
            }
        }
        .padding(.leading, 8)
        .frame(maxWidth: .infinity)
        .frame(height: height - 2.5)
        .contentShape(Rectangle())
        .simultaneousGesture(
            TapGesture().onEnded {
                isSearchFieldFocused = true
            }
        )
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(textFieldBackground)
                .padding(.vertical, 3)
                .onTapGesture {
                    isSearchFieldFocused = true
                }
        }
        .onHover { hovering in
            if isSearchFieldFocused {
                hoveringOverSearch = false
            } else {
                hoveringOverSearch = hovering
            }
        }
        .onChange(of: isSearchFieldFocused) { _, newValue in
            if newValue {
                hoveringOverSearch = false
            }
        }
        .animation(.bouncy, value: hoveringOverSearch)

    }

    private func moveSelection(_ direction: Int) {
        guard !searchSuggestions.isEmpty else { return }

        let currentIndex = searchSuggestions.firstIndex {
            $0.id == highlightedSuggestionID
        }

        let nextIndex: Int

        if let currentIndex {
            nextIndex = (
                currentIndex + direction + searchSuggestions.count
            ) % searchSuggestions.count
        } else {
            nextIndex = direction > 0 ? 0 : searchSuggestions.count - 1
        }

        highlightedSuggestionID = searchSuggestions[nextIndex].id
    }

    /// - Tag: SearchView_isSearchFocused
    private func markSearchFieldFocused(_ value: Bool) {
        target.isSearchFocused = value
    }

    private func search(_ search: String) {
        target.loadURL(search)
    }
}


// MARK: - Search View Button
/// This is what we wrap each button around
private struct SearchViewButton: View {
    let systemName: String
    let color: Color
    let size: CGFloat
    let action: () -> Void

    init(_ systemName: String, color: Color?, size: CGFloat, action: @escaping () -> Void) {
        self.systemName = systemName

        if let color {
            self.color = color
        } else {
            self.color = .primary.opacity(0.8)
        }
        self.action = action
        self.size = size
    }

    var body: some View {
        Button(action: action) {
            HoverBackground(innerColor: .black.opacity(0.1)) {
                Image(systemName: systemName)
                    .font(.system(size: size * 0.31, weight: .medium))
                    .foregroundStyle(color)
                    .frame(width: size - 10, height: size - 10)
                    .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    SearchView(
        height: 50,
        tabManager: TabManager(),
        isSearchFieldFocused: .constant(false),
        searchSuggestions: .constant([]),
        highlightedSuggestionID: .constant(nil),
        onSelectSuggestion: { _ in }
    )
}
