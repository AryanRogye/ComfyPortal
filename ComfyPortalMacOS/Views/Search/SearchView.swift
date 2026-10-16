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

    private var target: WebViewModel? {
        tabManager.activeTab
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
        VStack(spacing: 0) {
            HStack {
                SearchViewButton("chevron.left", color: target?.iconColor) {
                    target?.goBack()
                }
                .disabled(target?.canGoBack != true)

                SearchViewButton("chevron.right", color: target?.iconColor) {
                    target?.goForward()
                }
                .disabled(target?.canGoForward != true)

                SearchViewButton("arrow.clockwise", color: target?.iconColor) {
                    tabManager.reloadActiveTab()
                }

                if let target {
                    SearchTextField(
                        target: target,
                        isSearchFieldFocused: $isSearchFieldFocused,
                        searchSuggestions: $searchSuggestions,
                        highlightedSuggestionID: $highlightedSuggestionID,
                        onSearching: { str in
                            guard !str.isEmpty else {
                                searchSuggestions = []
                                highlightedSuggestionID = nil
                                return
                            }
                            self.searchSuggestions = self.searching(str)
                            highlightedSuggestionID = nil
                        },
                        onSelectSuggestion: onSelectSuggestion
                    )
                }
            }
            .padding(.leading, 8)
            .padding(.trailing)
            .frame(maxWidth: .infinity)
            .frame(height: height)

            Rectangle()
                .fill(.gray.opacity(0.3))
                .frame(maxWidth: .infinity)
                .frame(height: 1)

        }
        .background {
            if let target, let nsColor = target.dominantColorInPage {
                Color(nsColor: nsColor)
            } else {
                VisualEffectView()
            }
        }
            
    }
}

// MARK: - Textfield
private struct SearchTextField: View {

    @Bindable var target: WebViewModel
    @Binding var isSearchFieldFocused: Bool
    @Binding var searchSuggestions: [SearchSuggestion]
    @Binding var highlightedSuggestionID: SearchSuggestion.ID?

    let onSearching: (String) -> Void
    let onSelectSuggestion: (SearchSuggestion) -> Void

    var iconColor: Color? {
        target.iconColor ?? nil
    }

    @State private var hoveringOverSearch: Bool = false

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

    private var placeholderColor: NSColor {
        if let iconColor {
            return NSColor(iconColor)
        } else {
            return .placeholderTextColor
        }
    }

    private var textColor: NSColor {
        if let iconColor {
            return NSColor(iconColor.opacity(0.9))
        } else {
            return .black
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
                HoverBackground(innerColor: .primary.opacity(0.1)) {
                    Image(systemName: "link")
                        .foregroundStyle(iconColor ?? .black)
                        .padding(3)
                }
            }
            .buttonStyle(.plain)
            .frame(width: 18)

            ComfyTextField(
                placeholder: "Search with \(searchEngine.rawValue) or enter address",
                text: $target.search,
                isFocused: $isSearchFieldFocused,
                placeholderColor: placeholderColor,
                textColor: textColor,
                selectAllOnFocus: true,
                onSubmit: {
                    if let highlightedSuggestionID,
                       let suggestion = searchSuggestions.first(where: { $0.id == highlightedSuggestionID }) {
                        onSelectSuggestion(suggestion)
                        return
                    }
                    if target.search.isEmpty { return }
                    search(target.search)
                    isSearchFieldFocused = false
                },
                onMoveSelection: { direction in
                    guard !searchSuggestions.isEmpty else { return }
                    let currentIndex = searchSuggestions.firstIndex { $0.id == highlightedSuggestionID }
                    let nextIndex: Int
                    if let currentIndex {
                        nextIndex = (currentIndex + direction + searchSuggestions.count) % searchSuggestions.count
                    } else {
                        nextIndex = direction > 0 ? 0 : searchSuggestions.count - 1
                    }
                    highlightedSuggestionID = searchSuggestions[nextIndex].id
                },
                onEscape: {
                    highlightedSuggestionID = nil
                    searchSuggestions = []
                    isSearchFieldFocused = false
                },
                onFocusRequest: {
                    markSearchFieldFocused(true)
                },
                onFocusChange: { focused in
                    if !focused {
                        markSearchFieldFocused(false)
                        onSearching("")
                    }
                },
                onTextChange: { str in
                    onSearching(str)
                }
            )
        }
        .padding(.leading, 8)
        .frame(maxWidth: .infinity)
        .frame(height: 40)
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
    let action: () -> Void

    init(_ systemName: String, color: Color?, action: @escaping () -> Void) {
        self.systemName = systemName

        if let color {
            self.color = color
        } else {
            self.color = .primary.opacity(0.8)
        }
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HoverBackground(innerColor: .primary.opacity(0.1)) {
                Image(systemName: systemName)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(color)
                    .frame(width: 34, height: 36)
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
