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
    @Bindable var defaultsManager: DefaultsManager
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
    @State private var splitDragStart: CGFloat?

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

    @State private var downloadStartPosition: CGPoint? = nil
    @State private var downloadURL: URL? = nil
    @State private var downloadsPanelButton: CGPoint = .zero

    @State private var hoverTabInfo: HoverTabInfo? = nil
    @State private var currentOptionSelected: PanelOptions?

    let topTabBarHeight: CGFloat = 45
    let searchBarHeight: CGFloat = 40
    let browserPanelWidth: CGFloat = 35

    @State private var sidebarWidth: CGFloat = 500
    @GestureState private var dragOffset: CGFloat = 0

    private var effectiveSidebarWidth: CGFloat {
        min(900, max(350, sidebarWidth - dragOffset))
    }

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                if comfyPortalVM.isTabBarShowing {
                    topTabBar
                }
                if tabManager.tabs.first(where: { $0.id == tabManager.activeTabID })?.split == nil {
                    searchView
                }

                if let activeTab = tabManager.activeTab {
                    HStack(spacing: 0) {
                        browserView(activeTab: activeTab)

                        sidebarPanelContentView

                        Rectangle()
                            .frame(width: browserPanelWidth)
                    }
                    .animation(.smooth(duration: 0.3), value: currentOptionSelected)
                }
            }

            browserPanel

            if tabManager.tabs.first(where: { $0.id == tabManager.activeTabID })?.split == nil,
               !searchSuggestions.isEmpty {
                searchSuggestionsView
            }

            if let downloadStartPosition, let downloadURL {
                DownloadAnimationView(
                    downloadLocationStart: downloadStartPosition,
                    downloadLocationEnd: downloadsPanelButton,
                    downloadLocationURL: downloadURL,
                    onFinish: {
                        self.downloadStartPosition = nil
                        self.downloadURL = nil
                    }
                )
            }
        }
        .coordinateSpace(name: "browser")
        .overlay(alignment: .topLeading) {
            HoverTabInfoContainer(hoverTabInfo: hoverTabInfo)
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
            defaultsManager: defaultsManager,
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

    // MARK: - Browser View
    private func browserView(activeTab: WebViewModel) -> some View {
        Group {
            if let tabID = tabManager.activeTabID,
               let regular = tabManager.tabs.first(where: { $0.id == tabID }),
               let split = regular.split {
                let primary = regular.webViewModel
                GeometryReader { geometry in
                    HStack(spacing: 0) {
                        SplitBrowserPane(
                            pane: primary,
                            tabManager: tabManager,
                            passwordManager: passwordManager,
                            webDownloadManager: webDownloadManager,
                            blockStatsStore: blockStatsStore,
                            faviconService: faviconService,
                            searchBarHeight: searchBarHeight,
                            onFinishDownload: { point, url in
                                downloadStartPosition = point
                                downloadURL = url
                            }
                        )
                            .frame(width: max(0, geometry.size.width * split.dividerFraction - 4))
                        Rectangle()
                            .fill(.clear)
                            .frame(width: 8)
                            .contentShape(Rectangle())
                            .onHover { hovering in
                                if hovering { NSCursor.resizeLeftRight.push() }
                                else { NSCursor.pop() }
                            }
                            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                                guard geometry.size.width > 0 else { return }
                                if splitDragStart == nil { splitDragStart = split.dividerFraction }
                                split.dividerFraction = min(0.8, max(0.2, (splitDragStart ?? 0.5) + value.translation.width / geometry.size.width))
                            }.onEnded { _ in splitDragStart = nil })
                        SplitBrowserPane(
                            pane: split.webViewModel,
                            tabManager: tabManager,
                            passwordManager: passwordManager,
                            webDownloadManager: webDownloadManager,
                            blockStatsStore: blockStatsStore,
                            faviconService: faviconService,
                            searchBarHeight: searchBarHeight,
                            onFinishDownload: { point, url in
                                downloadStartPosition = point
                                downloadURL = url
                            }
                        )
                    }
                }
            } else {
                browserPane(activeTab)
                    .overlay(alignment: .topTrailing) {
                        if activeTab.isFindOnPageShown {
                            FindView(tab: activeTab)
                        }
                    }
            }
        }
        .overlay(alignment: .topTrailing) {
            PasswordPromptView(passwordManager: passwordManager)
        }
    }

    private func browserPane(_ pane: WebViewModel) -> some View {
        BrowserContentView(
            tabManager: tabManager,
            passwordManager: passwordManager,
            webDownloadManager: webDownloadManager,
            blockStatsStore: blockStatsStore,
            tab: pane,
            onFinishDownload: { point, url in
                downloadStartPosition = point
                downloadURL = url
            }
        )
    }

    // MARK: - Browser Panel
    @ViewBuilder
    private var browserPanel: some View {
        if let activeTab = tabManager.activeTab {
            VStack(spacing: 0) {
                topSpacer
                HStack(spacing: 0) {
                    Spacer()
                    BrowserPanel(
                        webDownloadManager: webDownloadManager,
                        downloadsPanelButton: $downloadsPanelButton,
                        target: activeTab,
                        width: browserPanelWidth,
                        onClickOption: panelOptionSelected
                    )
                }
            }
        }
    }

    // MARK: - Browser Panel View
    @ViewBuilder
    private var sidebarPanelContentView: some View {
        if let currentOptionSelected {

            divider

            switch currentOptionSelected {
            case .llm:
                LLMView()
                    .frame(width: effectiveSidebarWidth)
                    .transition(.move(edge: .trailing))
            case .taskManager:
                TaskManagerView(
                    tabManager: tabManager
                )
                .frame(width: effectiveSidebarWidth)
                .transition(.move(edge: .trailing))
            case .javascriptRunner:
                JavascriptRunnerView(
                    tabManager: tabManager
                )
                .frame(width: effectiveSidebarWidth)
                .transition(.move(edge: .trailing))
            case .downloads:
                DownloadsView(
                    webDownloadManager: webDownloadManager
                )
                .frame(width: effectiveSidebarWidth)
                .transition(.move(edge: .trailing))
            case .notes:
                NotesView(
                    notesManager: notesManager,
                    vm: notesViewModel
                )
                .frame(width: effectiveSidebarWidth)
                .transition(.move(edge: .trailing))
            }
        }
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
            .overlay {
                Color.clear
                    .frame(width: 8)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(
                            minimumDistance: 1,
                            coordinateSpace: .global
                        )
                        .updating($dragOffset) { value, state, _ in
                            state = value.translation.width
                        }
                            .onEnded { value in
                                sidebarWidth = min(
                                    900,
                                    max(350, sidebarWidth - value.translation.width)
                                )
                            }
                    )
                    .onContinuousHover { phase in
                        switch phase {
                        case .active:
                            NSCursor.resizeLeftRight.set()
                        case .ended:
                            NSCursor.arrow.set()
                        }
                    }
            }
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

        if currentOptionSelected == .notes, let controller = notesViewModel.notesController {
            guard !notesViewModel.isSaving else { return }
            notesViewModel.isSaving = true
            defer { notesViewModel.isSaving = false }
            do {
                try await controller.requestSave()
                self.notesViewModel.notesController = nil
            } catch {
                self.error = error.localizedDescription
                self.showError = true
                return
            }
        }

        if option == currentOptionSelected {
            self.currentOptionSelected = nil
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


/// Owns the search field and suggestions for one page in a split tab.
private struct SplitBrowserPane: View {
    @Bindable var pane: WebViewModel
    @Bindable var tabManager: TabManager
    @Bindable var passwordManager: PasswordManager
    @Bindable var webDownloadManager: WebDownloadManager
    @Bindable var blockStatsStore: BlockStatsStore
    @Bindable var faviconService: FaviconService
    let searchBarHeight: CGFloat
    let onFinishDownload: (CGPoint, URL) -> Void

    @State private var isSearchFieldFocused = false
    @State private var searchSuggestions: [SearchSuggestion] = []
    @State private var highlightedSuggestionID: SearchSuggestion.ID?

    var body: some View {
        VStack(spacing: 0) {
            SearchView(
                height: searchBarHeight,
                tabManager: tabManager,
                isSearchFieldFocused: $isSearchFieldFocused,
                searchSuggestions: $searchSuggestions,
                highlightedSuggestionID: $highlightedSuggestionID,
                onSelectSuggestion: { suggestion in
                    guard let url = suggestion.url else { return }
                    pane.loadURL(url)
                    searchSuggestions = []
                    highlightedSuggestionID = nil
                    isSearchFieldFocused = false
                },
                pane: pane
            )
            BrowserContentView(
                tabManager: tabManager,
                passwordManager: passwordManager,
                webDownloadManager: webDownloadManager,
                blockStatsStore: blockStatsStore,
                tab: pane,
                onFinishDownload: onFinishDownload
            )
            .overlay(alignment: .topTrailing) {
                if pane.isFindOnPageShown {
                    FindView(tab: pane)
                }
            }
        }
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
                        guard let url = suggestion.url else { return }
                        pane.loadURL(url)
                        searchSuggestions = []
                        highlightedSuggestionID = nil
                        isSearchFieldFocused = false
                    }
                }
                .padding(.top, searchBarHeight)
            }
        }
    }
}
