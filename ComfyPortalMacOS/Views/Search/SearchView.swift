//
//  SearchView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI
import Defaults
import SearchAutoComplete

struct SearchView: View {

    @Environment(\.colorScheme) private var colorScheme
    @Bindable var tabManager: TabManager
    let target: WebViewModel?
    let height: CGFloat
    let faviconService: FaviconService
    var onSelectSuggestion: (SearchSuggestion) -> Void
    @Binding var searchSuggestions: [SearchSuggestion]
    var onSearching: (String) -> Void

    @State private var highlightedSuggestionID: SearchSuggestion.ID?
    @State private var isShowingExtensions: Bool = false

    private var backgroundColor: Color {
        if let target, target.isShowingNewTabPage {
            return target.isPrivate
            ? Constants.Theme(colorScheme).newTabPrivateBackground
            : Constants.Theme(colorScheme).newTabBackground
        }
        let color: Color
        if let target, let nsColor = target.dominantColorInPage {
            color = Color(nsColor: nsColor)
        } else {
            color = Color(nsColor: .windowBackgroundColor)
        }
        return color
    }

    var body: some View {
            HStack {
                backButton

                forwardButton

                reloadButton

                if let target, !target.isShowingNewTabPage {
                    SearchTextField(
                        tabManager: tabManager,
                        target: target,
                        highlightedSuggestionID: $highlightedSuggestionID,
                        searchSuggestions: $searchSuggestions,
                        height: height,
                        onSearching: { str in
                            guard !str.isEmpty else {
                                searchSuggestions = []
                                highlightedSuggestionID = nil
                                self.onSearching(str)
                                return
                            }
                            self.onSearching(str)
                            highlightedSuggestionID = nil
                        },
                        onSelectSuggestion: { suggestion in
                            searchSuggestions = []
                            highlightedSuggestionID = nil
                            onSelectSuggestion(suggestion)
                        },
                        clearSearchSuggestions: { searchSuggestions = [] },
                    )
                    .id(target.id)


                    SearchViewButton("puzzlepiece.extension", color: target.iconColor, size: height) {
                        isShowingExtensions.toggle()
                    }
                    .popover(isPresented: $isShowingExtensions, arrowEdge: .bottom) {
                        AllExtensionsView(height: height)
                    }

                    SearchViewButton("ellipsis", color: target.iconColor, size: height, rotation: 90) {
                    }

                } else {
                    Spacer()
                }
            }
            .padding(.leading, 8)
            .padding(.trailing)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background {
                return UnevenRoundedRectangle(topLeadingRadius: 12, topTrailingRadius: 12)
                    .fill(backgroundColor)
            }
            .overlay(alignment: .top) {
                if !searchSuggestions.isEmpty, target?.isSearchFocused == true {
                    FloatingOverlayPanel(
                        overlayHeight: min(20 + CGFloat(searchSuggestions.count) * 48, 308)
                    ) {
                        SearchSuggestionsList(
                            faviconService: faviconService,
                            suggestions: searchSuggestions,
                            highlightedID: highlightedSuggestionID,
                        ) { suggestion in
                            searchSuggestions = []
                            highlightedSuggestionID = nil
                            onSelectSuggestion(suggestion)
                        }
                    }
                    // The search view already sits below the tab bar; this spaces
                    // the popup below its own search field.
                    .padding(.top, height)
                }
            }
            .zIndex(1)
            .onChange(of: target?.id) {
                /// do not clear search focused on id change
                /// this causes searchView to not be focused on launch anymore
                searchSuggestions = []
                highlightedSuggestionID = nil
            }
    }

    private var backButton: some View {
        SearchViewButton("chevron.left", color: target?.iconColor, size: height) {
            target?.goBack()
        }
        .disabled(target?.canGoBack != true)
    }

    private var forwardButton: some View {
        SearchViewButton("chevron.right", color: target?.iconColor, size: height) {
            target?.goForward()
        }
        .disabled(target?.canGoForward != true)
    }

    private var reloadButton: some View {
        SearchViewButton("arrow.clockwise", color: target?.iconColor, size: height) {
            target?.reload()
        }
    }
}

// MARK: - Search View Button
/// This is what we wrap each button around
private struct SearchViewButton: View {
    let systemName: String
    let color: Color
    let size: CGFloat
    var rotation: Double
    let action: () -> Void

    init(_ systemName: String, color: Color?, size: CGFloat, rotation: Double = 0, action: @escaping () -> Void) {
        self.systemName = systemName

        if let color {
            self.color = color
        } else {
            self.color = .primary.opacity(0.8)
        }
        self.action = action
        self.size = size
        self.rotation = rotation
    }

    var body: some View {
        Button(action: action) {
            HoverBackground(innerColor: .black.opacity(0.1)) {
                Image(systemName: systemName)
                    .rotationEffect(.degrees(rotation))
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
        tabManager: .init(),
        target: .init(services: WebViewModelServices(
            networkFilteringService: NetworkFilteringService(),
            popupFilteringService: PopupFilteringService(),
            searchCoordinator: SearchCoordinator()
        )),
        height: 50,
        faviconService: FaviconService(),
        onSelectSuggestion: { _ in },
        searchSuggestions: .constant([]),
        onSearching: { _ in [] }
    )
}
