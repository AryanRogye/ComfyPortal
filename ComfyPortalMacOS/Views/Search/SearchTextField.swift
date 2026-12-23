//
//  SearchTextField.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/14/26.
//

import SwiftUI
import Defaults
import SearchAutoComplete

struct SearchTextField: View {

    @Environment(\.colorScheme) private var colorScheme
    @Bindable var tabManager: TabManager
    @Bindable var target: WebViewModel
    @Binding var highlightedSuggestionID: SearchSuggestion.ID?
    @Binding var searchSuggestions: [SearchSuggestion]
    let height: CGFloat

    let onSearching: (String) -> Void
    let onSelectSuggestion: (SearchSuggestion) -> Void
    let clearSearchSuggestions: () -> Void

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

        if target.isSearchFocused {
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
            if target.dominantColorInPage?.isDark() == true {
                return .white
            } else {
                return .black
            }
        }
    }

    var iconColor: Color? {
        target.iconColor ?? nil
    }

    private var textColor: Color {
        if let iconColor {
            return iconColor.opacity(0.9)
        } else {
            if target.dominantColorInPage?.isDark() == true {
                return .white
            } else {
                return .black
            }
        }
    }

    var body: some View {
        HStack(alignment: .center) {
            Button(action: {
                target.isSearchFocused = false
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
            /// when target's searchFocused value is set we set the
            /// textfield to focus it
            .onChange(of: target.isSearchFocused) { _, focused in
                if textFieldFocused != focused {
                    textFieldFocused = focused
                }

                if focused {
                    hoveringOverSearch = false
                }
            }
            /// when the textfield focus value changes we apply it
            .onChange(of: textFieldFocused) { _, focused in
                if target.isSearchFocused != focused {
                    target.isSearchFocused = focused
                }

                /// clear search suggestions if not focused anymore
                if !focused {
                    onSearching("")
                }
            }
            /// when the textfield text is changed
            .onChange(of: target.search) { _, newValue in
                /// make sure textfield is in focus
                guard textFieldFocused else { return }
                /// start searching, this populates the search suggestions
                onSearching(newValue)
            }
            .foregroundStyle(textColor)
            .onSubmit {
                submit()
            }
            .onKeyPress(.rightArrow) {
                acceptSelectionIfPossible()
                return .handled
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
                clearSearchSuggestions()
                target.isSearchFocused = false
                return .handled
            }
            .onAppear {
                textFieldFocused = target.isSearchFocused
            }
        }
        .padding(.leading, 8)
        .frame(maxWidth: .infinity)
        .frame(height: height - 2.5)
        .contentShape(Rectangle())
        .simultaneousGesture(
            TapGesture().onEnded {
                target.isSearchFocused = true
            }
        )
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(textFieldBackground)
                .padding(.vertical, 3)
                .onTapGesture {
                    target.isSearchFocused = true
                }
        }
        .onHover { hovering in
            if target.isSearchFocused {
                hoveringOverSearch = false
            } else {
                hoveringOverSearch = hovering
            }
        }
        .animation(.bouncy, value: hoveringOverSearch)
        .background {
            Button("") { submit(openInNewTab: true) }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!textFieldFocused)
                .opacity(0)
                .accessibilityHidden(true)
        }
    }

    private func submit(openInNewTab: Bool = false) {
        if let highlightedSuggestionID,
           let suggestion = searchSuggestions.first(where: { $0.id == highlightedSuggestionID }) {
            onSelectSuggestion(suggestion)
            return
        }
        if target.search.isEmpty { return }

        if openInNewTab {
            print("Called Add Tab With Search And Modifier")
            tabManager.addTab(switchTo: true, loadingSearch: target.search)
        } else {
            target.loadURL(target.search)
        }
        target.isSearchFocused = false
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
            self.target.search = searchSuggestions[currentIndex].title
        case .history:
            self.target.search = searchSuggestions[currentIndex].url?.absoluteString ?? self.target.search
        case .openTab:
            self.target.search = searchSuggestions[currentIndex].url?.absoluteString ?? self.target.search
        case .search:
            self.target.search = searchSuggestions[currentIndex].title
        case .timeZone:
            return
        }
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
}
