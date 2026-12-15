//
//  ComfyPortalTabBar.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/28/26.
//

import SwiftUI
import SearchAutoComplete
import UIKit

struct ComfyPortalTabBar: View {

    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    @Bindable var sizing: TabBarSizing
    @Binding var isShowingAllTabs: Bool
    @Binding var searchSuggestions: [SearchSuggestion]

    private var target: WebViewModel? {
        tabManager.activeTab
    }

    @FocusState private var isSearchFocused
    @State private var search: String = ""

    var body: some View {
        GeometryReader { geo in
            VStack {
                ComfyPortalTabView(
                    tabManager: tabManager,
                    target: target,
                    sizing: sizing,
                    isShowingAllTabs: $isShowingAllTabs,
                    isSearchFocused: $isSearchFocused,
                    search: $search,
                    searchSuggestions: $searchSuggestions,
                )
                if sizing.showExpandedTabView {
                    SearchSuggestionsList(
                        searchSuggestions: searchSuggestions,
                        faviconService: faviconService,
                        onSearch: searchSuggestion
                    )
                }

                Spacer()
            }
            .padding(.horizontal, sizing.showExpandedTabView ? 16 : 26)
            .padding(.vertical)
            .frame(width: geo.size.width, height: sizing.height)
            .clipShape(sizing.shape)
            .if(!isShowingAllTabs) {
                $0.glassEffect(.regular, in: sizing.shape)
            }
            .contentShape(sizing.shape)
            .gesture(
                DragGesture(coordinateSpace: .named("TabBarDragSpace"))
                    .onChanged { value in
                        guard !isShowingAllTabs else { return }
                        guard let maxHeight = sizing.maxHeight else { return }
                        sizing.height = min(
                            max(sizing.minHeight, sizing.startingHeight - value.translation.height),
                            maxHeight
                        )

                        sizing.triggerTabView()
                    }
                    .onEnded { value in
                        guard !isShowingAllTabs else { return }
                        guard let maxHeight = sizing.maxHeight else { return }
                        let target: CGFloat

                        if value.translation.height > 0 {
                            // Dragged down → always collapse
                            target = sizing.minHeight
                        } else {
                            // Dragged up → expand if past halfway
                            target = sizing.heightPhase >= 0.25
                            ? maxHeight
                            : sizing.minHeight
                        }
                        withAnimation(.snappy) {
                            sizing.height = target
                        }

                        sizing.startingHeight = target
                        sizing.triggerTabView()
                    }
            )
            .position(
                x: geo.size.width / 2,
                y: (geo.size.height + geo.safeAreaInsets.bottom) - sizing.height / 2
            )
        }
        .onGeometryChange(for: CGSize.self) {
            $0.size
        } action: { newValue in
            if !sizing.showExpandedTabView {
                self.sizing.maxHeight = newValue.height * 0.75
            }
        }
        .coordinateSpace(name: "TabBarDragSpace")
    }

    private func searchSuggestion(_ suggestion: SearchSuggestion) {
        let isPrivate = target?.isPrivate ?? false
        switch suggestion.kind {
        case .history, .openTab:
            // iOS opens the suggested URL in a new tab.
            guard let url = suggestion.url else { return }
            tabManager.addTab(isPrivate: isPrivate, url: url.absoluteString)
        case .search:
            tabManager.addTab(isPrivate: isPrivate, url: suggestion.query ?? suggestion.url?.absoluteString ?? suggestion.title)
        case .calculator, .timeZone:
            UIPasteboard.general.string = suggestion.title
        }

        tabManager.services.searchCoordinator.autoCompleteManager.cancel()
        searchSuggestions.removeAll()
        withAnimation(.bouncy(duration: 0.4, extraBounce: 0.15)) {
            isSearchFocused = false
            sizing.collapseTabView()
            search = ""
        }
    }
}

#Preview {
    ComfyPortalTabBar(
        tabManager: TabManager(),
        faviconService: FaviconService(),
        sizing: TabBarSizing(),
        isShowingAllTabs: .constant(false),
        searchSuggestions: .constant([]),
    )
}
