//
//  ComfyPortalView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/5/26.
//

import SwiftUI
import Defaults
import WebKit
import SearchAutoComplete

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
    @Bindable var whatsNewManager: WhatsNewManager

    @State private var showMoreInfoContextMenu: Bool = false
    @State private var openNotes: Bool = false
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

    @State private var peekConfig: PeekConfig?
    /// The page shown inside the peek. Owned here (not as @State inside `PeekOverlay`)
    /// so it is created once per shift click instead of on every parent update.
    @State private var peekTab: WebViewModel?

    /// Frame of the area under the top tab bar, in the "browser" coordinate space.
    /// Same rect whether or not the active tab is split.
    /// e.g. window 1200x800 with the tab bar showing -> (0, 45, 1200, 755)
    @State private var browserContentRect: CGRect = .zero

    @State private var searchSuggestions: [SearchSuggestion] = []

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let target, !target.webViewModel.isShowingNewTabPage {
                if let nsColor = target.webViewModel.dominantColorInPage {
                    if let t = target as? RegularTab {
                        Color(nsColor: nsColor)
                            .padding(
                                .top,
                                (t.split == nil ? searchBarHeight : 0)
                                + (comfyPortalVM.isTabBarShowing ? topTabBarHeight : 0)
                            )
                    } else {
                        Color(nsColor: nsColor)
                            .padding(
                                .top,
                                searchBarHeight
                                + (comfyPortalVM.isTabBarShowing ? topTabBarHeight : 0)
                            )
                    }
                }
            }

            VStack(spacing: 0) {
                if comfyPortalVM.isTabBarShowing {
                    topTabBar
                }

                /// Everything under the tab bar, split or not, is measured as one area.
                VStack(spacing: 0) {
                    if let tabID = tabManager.activeTabID,
                       let primary = tabManager.tabs.first(where: { $0.id == tabID }),
                       let split = primary.split {
                        HStack(spacing: 0) {
                            HStack(spacing: 12) {

                                /// Regular Browser
                                VStack(spacing: 0) {
                                    searchView(target: primary.webViewModel)
                                    browserView(activeTab: primary.webViewModel)
                                        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 12, bottomTrailingRadius: 12))
                                }
                                .overlay {
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(.white.opacity(
                                            !primary.isSplitFocused && (primary.webViewModel.isWebViewFocused || primary.webViewModel.isSearchFocused)
                                            ? 0.4
                                            : 0.2
                                        ))
                                }

                                /// Split Browser
                                VStack(spacing: 0) {
                                    searchView(target: split.webViewModel)
                                    browserView(activeTab: split.webViewModel)
                                        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 12, bottomTrailingRadius: 12))
                                }
                                .overlay {
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(.white.opacity(
                                            primary.isSplitFocused ? 0.4 : 0.2
                                        ))
                                }
                            }

                            sidebarPanelContentView

                            Rectangle()
                                .fill(.clear)
                                .frame(width: browserPanelWidth)
                        }
                        .padding(4)
                    } else if let activeTab = tabManager.activeTab {
                        searchView(target: activeTab)
                        HStack(spacing: 0) {
                            browserView(activeTab: activeTab)

                            sidebarPanelContentView

                            Rectangle()
                                .fill(.clear)
                                .frame(width: browserPanelWidth)
                        }
                        .animation(.smooth(duration: 0.3), value: currentOptionSelected)
                    }
                }
                .onGeometryChange(for: CGRect.self) { proxy in
                    proxy.frame(in: .named("browser"))
                } action: { rect in
                    browserContentRect = rect
                }
            }

            browserPanel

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

            if let peekConfig, let peekTab {
                /// Expanded peek should sit under the search bar, over the web content only.
                /// Split panes also sit inside a 4pt padding, so trim that on every side first.
                /// e.g. not split, rect (0, 45, 1200, 755) -> (0, 85, 1200, 715)
                let splitPadding: CGFloat = target.flatMap { ($0 as? RegularTab)?.split } != nil ? 4 : 0
                let peekExpandedRect = CGRect(
                    x: browserContentRect.minX + splitPadding,
                    y: browserContentRect.minY + splitPadding + searchBarHeight,
                    width: browserContentRect.width - splitPadding * 2,
                    height: browserContentRect.height - splitPadding * 2 - searchBarHeight
                )


                PeekOverlay(
                    peekConfig: peekConfig,
                    tab: peekTab,
                    browserContentRect: peekExpandedRect,
                    tabManager: tabManager,
                    comfyPortalVM: comfyPortalVM,
                    passwordManager: passwordManager,
                    webDownloadManager: webDownloadManager,
                    blockStatsStore: blockStatsStore,
                    faviconService: faviconService,
                    whatsNewManager: whatsNewManager,
                    onFinishDownload: { point, url in
                        downloadStartPosition = point
                        downloadURL = url
                    },
                    onExpand: {
                    }
                ) {
                    self.peekTab = nil
                    self.peekConfig = nil
                }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if let copiedResult = comfyPortalVM.copiedResult {
                CopyToClipboardView(result: copiedResult.value)
                    .id(copiedResult.id)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    .task(id: copiedResult.id) {
                        try? await Task.sleep(for: .seconds(5))
                        guard !Task.isCancelled else { return }
                        withAnimation(.easeIn(duration: 0.28)) {
                            self.comfyPortalVM.copiedResult = nil
                        }
                    }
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
            onHoverAreaForTab: { info in
                hoverTabInfo = info
            }
        )
    }

    // MARK: - Search View
    private func searchView(target: WebViewModel) -> some View {
        SearchView(
            tabManager: tabManager,
            target: target,
            height: searchBarHeight,
            faviconService: faviconService,
            onSelectSuggestion: { suggestion in
                selectSuggestion(suggestion, from: target)
            },
            searchSuggestions: $searchSuggestions,
            onSearching: { value in
                tabManager.services.searchCoordinator.suggestions(
                    for: value,
                    with: target.searchEngine,
                    tabs: tabManager.tabs,
                    isPrivate: target.isPrivate,
                    completion: { suggestions in
                        self.searchSuggestions = suggestions
                    }
                )
            }
        )
    }

    // MARK: - Browser View
    private func browserView(activeTab: WebViewModel) -> some View {
        BrowserContentView(
            tabManager: tabManager,
            comfyPortalVM: comfyPortalVM,
            passwordManager: passwordManager,
            webDownloadManager: webDownloadManager,
            blockStatsStore: blockStatsStore,
            tab: activeTab,
            faviconService: faviconService,
            whatsNewManager: whatsNewManager,
            onFinishDownload: { point, url in
                downloadStartPosition = point
                downloadURL = url
            },
            didJustShiftClickOver: { config in
                /// if any is set then we dont trigger UI
                guard peekConfig == nil else { return }
                self.peekTab = WebViewModel(services: tabManager.services, websiteDataStore: tabManager.profile.websiteDataStore())
                self.peekConfig = config
            }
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
    }

    // MARK: - Browser Panel
    @ViewBuilder
    private var browserPanel: some View {
        if let tabID = tabManager.activeTabID,
           let primary = tabManager.tabs.first(where: { $0.id == tabID }),
           primary.split != nil {
            /// TODO CHANGE THIS TO BE SPECIFIC PANEL
            VStack(spacing: 0) {
                topSpacerNoSpaceBarHeight
                HStack(spacing: 0) {
                    Spacer()
                    BrowserPanel(
                        webDownloadManager: webDownloadManager,
                        downloadsPanelButton: $downloadsPanelButton,
                        target: primary.webViewModel,
                        width: browserPanelWidth,
                        onClickOption: panelOptionSelected
                    )
                }
            }
        } else if let activeTab = tabManager.activeTab {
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
    private var topSpacerNoSpaceBarHeight: some View {
        /// we use combination of the height for the tabbar and avoiding the spaceBarHeight
        Color.clear
            .frame(
                height: (comfyPortalVM.isTabBarShowing ? topTabBarHeight : 0)
            )
    }
    private var topSpacer: some View {
        /// Keep the browser panel below the tab bar and search field.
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

    private func selectSuggestion(_ suggestion: SearchSuggestion, from target: WebViewModel) {
        switch suggestion.kind {
        case .search:
            target.isSearchFocused = false
            target.loadURL(suggestion.title)
        case .calculator, .timeZone:
            NSPasteboard.general.clearContents()
            guard NSPasteboard.general.setString(suggestion.title, forType: .string) else { return }
            withAnimation(.spring(duration: 0.48, bounce: 0.22)) {
                comfyPortalVM.copiedResult = (UUID(), suggestion.title)
            }
            return
        case .history, .openTab:
            guard let url = suggestion.url else { return }
            target.isSearchFocused = false
            target.loadURL(url)
            return
        }
    }
}
