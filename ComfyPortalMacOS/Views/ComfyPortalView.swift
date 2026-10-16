//
//  ComfyPortalView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/5/26.
//

import SwiftUI
import Defaults
import WebKit

struct HoverTabInfo {
    let tab: any Tab
    let point: CGPoint?
}

struct ComfyPortalView: View {
    @Bindable var tabManager: TabManager
    @Bindable var comfyPortalVM: ComfyPortalViewModel
    @Bindable var passwordManager: PasswordManager
    @Bindable var faviconService: FaviconService
    @Bindable var blockStatsStore: BlockStatsStore

    @State private var showMoreInfoContextMenu: Bool = false
    @State private var openNotes: Bool = false
    @State private var searchSuggestions: [SearchSuggestion] = []
    @State private var highlightedSuggestionID: SearchSuggestion.ID?

    var isShowingAISidebar: Bool {
        if let activeTab = tabManager.activeTab, let url = activeTab.currentURL, let host = url.host, host.contains("outlook"), activeTab.showAISidebar {
            return true
        }
        return false
    }

    var target: any Tab? {
        tabManager.activeRawTab
    }

    @State private var hoverTabInfo: HoverTabInfo? = nil

    var body: some View {
        HStack(spacing: 0) {
            ZStack {
                Rectangle()
                    .fill(Color(hex: "#EBEBEB")!)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .if(isShowingAISidebar && target != nil) {
                        $0.shadow(
                            color: .black.opacity(0.22),
                            radius: 12,
                            x: 4
                        )
                    }
                VStack(spacing: 0) {
                    if comfyPortalVM.isTabBarShowing {
                        TopTabContainer(
                            tabManager: tabManager,
                            faviconService: faviconService,
                            isSearchFieldFocused: $comfyPortalVM.isSearchFieldFocused,
                            onHoverAreaForTab: { info in
                                hoverTabInfo = info
                            }
                        )
                    }
                    SearchView(
                        tabManager: tabManager,
                        showMoreInfoContextMenu: $showMoreInfoContextMenu,
                        isSearchFieldFocused: $comfyPortalVM.isSearchFieldFocused,
                        searchSuggestions: $searchSuggestions,
                        highlightedSuggestionID: $highlightedSuggestionID,
                        onSelectSuggestion: selectSuggestion
                    )

                    if let activeTab = tabManager.activeTab {
                        HSplitView {
                            BrowserContentView(
                                tabManager: tabManager,
                                passwordManager: passwordManager,
                                blockStatsStore: blockStatsStore,
                                tab: activeTab,
                            )
                            .overlay(alignment: .topTrailing) {
                                VStack(alignment: .trailing) {
                                    if activeTab.isFindOnPageShown {
                                        FindView(tab: activeTab)
                                    }
                                    if showMoreInfoContextMenu {
                                        BrowserContextMenu(
                                            showMoreInfoContextMenu: $showMoreInfoContextMenu,
                                            openNotes: $openNotes
                                        )
                                    }
                                    PasswordPromptView(passwordManager: passwordManager)
                                }
                            }
                            if openNotes {
                                NotesView()
                            }
                        }
                    } else {
                        Text("No Active Tab")
                    }
                }

                if !searchSuggestions.isEmpty {
                    VStack {
                        /// we use 100 for the length of the tabbar and the searchview
                        Color.clear
                            .frame(height: 100)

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
                        .frame(maxWidth: .infinity)

                        Spacer()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

            }
            .coordinateSpace(name: "browser")
            .overlay(alignment: .topLeading) {
                GeometryReader { geometry in
                    if let hoverTabInfo, let point = hoverTabInfo.point {
                        let width = min(260, max(0, geometry.size.width - 24))
                        HoverTabInfoView(info: hoverTabInfo)
                            .id(hoverTabInfo.tab.id)
                            .frame(width: width)
                            .offset(
                                x: max(12, min(point.x - width / 2, geometry.size.width - width - 12)),
                                y: max(62, point.y + 12)
                            )
                    }
                }
                .allowsHitTesting(false)
            }
            if isShowingAISidebar, let target {
                AIChatView(target: target)
            }
        }
    }

    private func selectSuggestion(_ suggestion: SearchSuggestion) {
        guard let url = suggestion.url else { return }
        searchSuggestions = []
        highlightedSuggestionID = nil
        comfyPortalVM.isSearchFieldFocused = false
        tabManager.addTab(switchTo: true, loadingUrl: url)
    }
}
