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
    @Bindable var notesManager: NotesManager
    @Bindable var webDownloadManager: WebDownloadManager

    @State private var showMoreInfoContextMenu: Bool = false
    @State private var openNotes: Bool = false
    @State private var searchSuggestions: [SearchSuggestion] = []
    @State private var highlightedSuggestionID: SearchSuggestion.ID?
    @State private var notesViewModel = NotesViewModel()

    @State private var error: String?
    @State private var showError: Bool = false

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
    @State private var currentOptionSelected: PanelOptions?

    let topTabBarHeight: CGFloat = 50
    let searchBarHeight: CGFloat = 50
    let browserPanelWidth: CGFloat = 50

    private var backgroundView: some View {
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
    }

    var body: some View {
        HStack(spacing: 0) {
            ZStack {
                backgroundView

                VStack(spacing: 0) {
                    if comfyPortalVM.isTabBarShowing {
                        topTabBar
                    }
                    searchView

                    if let activeTab = tabManager.activeTab {
                        HStack(spacing: 0) {
                            BrowserContentView(
                                tabManager: tabManager,
                                passwordManager: passwordManager,
                                webDownloadManager: webDownloadManager,
                                blockStatsStore: blockStatsStore,
                                tab: activeTab,
                            )
                            .overlay(alignment: .topTrailing) {
                                VStack(alignment: .trailing) {
                                    /// Find On Page
                                    if activeTab.isFindOnPageShown {
                                        FindView(tab: activeTab)
                                    }
                                    /// Password Prompt View
                                    PasswordPromptView(passwordManager: passwordManager)
                                }
                            }

                            if let currentOptionSelected {

                                divider

                                switch currentOptionSelected {
                                case .notes:
                                    NotesView(
                                        notesManager: notesManager,
                                        vm: notesViewModel
                                    )
                                    .frame(width: 300)
                                    .transition(.move(edge: .trailing))
                                }
                            }

                            Rectangle()
                                .frame(width: browserPanelWidth)
                        }
                        .animation(.smooth(duration: 0.3), value: currentOptionSelected)
                    }
                }

                if let activeTab = tabManager.activeTab {
                    VStack(spacing: 0) {
                        topSpacer
                        HStack(spacing: 0) {
                            Spacer()
                            BrowserPanel(
                                target: activeTab,
                                width: browserPanelWidth,
                                onClickOption: panelOptionSelected
                            )
                        }
                    }
                }

                /// render selected panel tab here

                if !searchSuggestions.isEmpty {
                    searchSuggestionsView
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
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
    }

    // MARK: - Top Tab Bar
    private var topTabBar: some View {
        TopTabContainer(
            height: topTabBarHeight,
            tabManager: tabManager,
            faviconService: faviconService,
            isSearchFieldFocused: $comfyPortalVM.isSearchFieldFocused,
            onHoverAreaForTab: { info in
                hoverTabInfo = info
            }
        )
    }

    // MARK: - Search View
    private var searchView: some View {
        SearchView(
            height: searchBarHeight,
            tabManager: tabManager,
            isSearchFieldFocused: $comfyPortalVM.isSearchFieldFocused,
            searchSuggestions: $searchSuggestions,
            highlightedSuggestionID: $highlightedSuggestionID,
            onSelectSuggestion: selectSuggestion
        )
    }

    // MARK: - Search Suggestions View
    private var searchSuggestionsView: some View {
        VStack {
            topSpacer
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

    // MARK: - Dividier
    private var divider: some View {
        Rectangle()
            .fill(.gray.opacity(0.3))
            .frame(width: 1)
            .frame(maxHeight: .infinity)
    }

    // MARK: - Top Spacer
    private var topSpacer: some View {
        /// we use combination of the height for the tabbar and the searchview
        Color.clear
            .frame(
                height: searchBarHeight +
                (comfyPortalVM.isTabBarShowing ? topTabBarHeight : 0)
            )
    }

    private func panelOptionSelected(_ option: PanelOptions) async {
        if option == currentOptionSelected {
            if option == .notes, let controller = notesViewModel.notesController {
                guard !notesViewModel.isSaving else { return }
                notesViewModel.isSaving = true
                defer { notesViewModel.isSaving = false }
                do {
                    try await controller.requestSave()
                    self.notesViewModel.notesController = nil
                    self.currentOptionSelected = nil
                } catch {
                    self.error = error.localizedDescription
                    self.showError = true
                }
            } else {
                self.currentOptionSelected = nil
            }

            return
        }
        self.currentOptionSelected = option
    }

    private func selectSuggestion(_ suggestion: SearchSuggestion) {
        guard let url = suggestion.url else { return }
        searchSuggestions = []
        highlightedSuggestionID = nil
        comfyPortalVM.isSearchFieldFocused = false
        tabManager.addTab(switchTo: true, loadingUrl: url)
    }
}
