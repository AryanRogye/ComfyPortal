//
//  PortalView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI
import PhotosUI
import WebKit

///// Main screen: full-bleed web view + tab bar + navigation toolbar.
//struct PortalView: View {
//
//    @State private var passkeyService = PasskeyService()
//    @State private var faviconService = FaviconService()
//    @State private var tabManager = TabManager()
//    @State private var defaultsManager = DefaultsManager()
//
//    @State private var showSidebar = false
//    @State private var showAdvancedVideo = false
//    @AppStorage("ShowIntelligence") private var showIntelligence = false
//
//    @Environment(\.scenePhase) private var scenePhase
//
//    @State private var imageToSave: UIImage?
//    @State private var error: String?
//    @State private var showError: Bool = false
//
//    @State private var addressBarText: String = ""
//    @State private var searchPreference: SearchPreference = .activeTab
//    @State private var searchSuggestions: [SearchSuggestion] = []
//    @FocusState private var isAddressBarFocused: Bool
//
//    var body: some View {
//        ZStack {
//            VStack(spacing: 0) {
//                PortalContainer(showSidebar: $showSidebar) {
//                    Rectangle()
//                        .fill(.ultraThinMaterial)
//                        .ignoresSafeArea()
//
//                    /// Main Content Here
//                    VStack(spacing: 0) {
//                        /// Top Bar
//                        TopBar(
//                            tabManager: tabManager,
//                            showSidebar: $showSidebar,
//                            showAdvancedVideo: $showAdvancedVideo,
//                            searchPreference: $searchPreference,
//                            searchSuggestions: $searchSuggestions,
//                            addressBarText: $addressBarText,
//                            isAddressBarFocused: $isAddressBarFocused,
//                            onScreenshot: onScreenshot,
//                        )
//                        .environment(defaultsManager)
//
//                        if searchSuggestions.isEmpty {
//                            /// Web View
//                            BrowserSplitLayout {
//                                if let activeTab = tabManager.activeTab {
//                                    BrowserContentView(
//                                        tab: activeTab,
//                                        showAdvancedVideo: showAdvancedVideo
//                                    )
//
//                                    if let splitTab = tabManager.splitTab {
//                                        BrowserContentView(
//                                            tab: splitTab,
//                                            showAdvancedVideo: showAdvancedVideo
//                                        )
//                                    }
//                                }
//                            }
//                        } else {
//                            SearchSuggestionsList(
//                                searchSuggestions: searchSuggestions,
//                                faviconService: faviconService,
//                                onSearch: searchSuggestion
//                            )
//                        }
//                    }
//                } sidebar: {
//                    SidebarView(
//                        showSidebar: $showSidebar,
//                        showIntelligence: $showIntelligence,
//                        tabManager: tabManager,
//                        faviconService: faviconService
//                    )
//                    .environment(passkeyService)
//                    .environment(defaultsManager)
//                }
//                if showIntelligence, let activeTab = tabManager.activeTab {
//                    IntelligenceView(currentTab: activeTab)
//                }
//            }
//
//            if let imageToSave {
//                SavePhotosUI(
//                    imageToSave: imageToSave,
//                    error: $error,
//                    showError: $showError,
//                    onFinished: { self.imageToSave = nil }
//                )
//            }
//        }
//        .onChange(of: tabManager.splitTabID) { _, newValue in
//            /// if we dont have a split value set dont show a video player
//            if newValue == nil {
//                showAdvancedVideo = false
//            }
//        }
//        .onChange(of: scenePhase) { _, phase in
//            switch phase {
//            case .active:
//                passkeyService.refreshAuthorizationState()
//            case .background:
//                tabManager.saveTabs()
//                Task { await MicrosoftSessionStore.shared.saveSnapshot() }
//            default:
//                break
//            }
//        }
//        .alert(isPresented: $showError) {
//            Alert(
//                title: Text("Error"),
//                message: Text("\(error, default: "Unknown Error")")
//            )
//        }
//    }
//
//    private func searchSuggestion(_ suggestion: SearchSuggestion) {
//        if let target = (searchPreference == .splitTab ? tabManager.splitTab : nil) ?? tabManager.activeTab {
//            if let url = suggestion.url {
//                // This search flow was ported from macOS, where open-tab suggestions
//                // switch to the existing tab. On iOS, selecting a suggestion should
//                // continue navigation in the current/new tab, so we intentionally
//                // load the URL instead of calling tabManager.switchTo(_:).
//                target.loadURL(url.absoluteString)
//                searchSuggestions.removeAll()
//                withAnimation(.bouncy(duration: 0.4, extraBounce: 0.15)) {
//                    isAddressBarFocused = false
//                    addressBarText = ""
//                }
//            }
//        }
//    }
//
//    private func onScreenshot() {
//        switch searchPreference {
//        case .activeTab:
//            tabManager.activeTab?.webView.takeSnapshot(with: .none, completionHandler: save)
//        case .splitTab:
//            tabManager.splitTab?.webView.takeSnapshot(with: .none, completionHandler: save)
//        }
//    }
//
//    private func save(_ image: UIImage?, error: (any Error)?) {
//        if let error {
//            self.error = error.localizedDescription
//            self.showError = true
//            return
//        }
//        guard let image else {
//            self.error = "No image to save."
//            self.showError = true
//            return
//        }
//
//        self.imageToSave = image
//    }
//}

/// Main screen: full-bleed web view + tab bar + navigation toolbar.
struct PortalView: View {

    @State private var passkeyService = PasskeyService()
    @State private var faviconService = FaviconService()
    @State private var tabManager = TabManager()
    @State private var defaultsManager = DefaultsManager()

    @State private var showSidebar = false
    @State private var showAdvancedVideo = false
    @AppStorage("ShowIntelligence") private var showIntelligence = false

    @Environment(\.scenePhase) private var scenePhase

    @State private var imageToSave: UIImage?
    @State private var error: String?
    @State private var showError: Bool = false

    @State private var addressBarText: String = ""
    @State private var searchPreference: SearchPreference = .activeTab
    @State private var searchSuggestions: [SearchSuggestion] = []
    @FocusState private var isAddressBarFocused: Bool

    var body: some View {
        ZStack {
            ComfyPortalBackground()

            if let activeTab = tabManager.activeTab {
                GeometryReader { geo in
                    BrowserContentView(
                        tab: activeTab,
                        showAdvancedVideo: showAdvancedVideo
                    )
                    .frame(
                        width: geo.size.width,
                        height: max(1,(geo.size.height + geo.safeAreaInsets.bottom) - 70)
                    )
                }
            }

            ComfyPortalTabBar(
                tabManager: tabManager,
                faviconService: faviconService,
                searchSuggestions: $searchSuggestions
            )
        }

//        ZStack {
//            VStack(spacing: 0) {
//                PortalContainer(showSidebar: $showSidebar) {
//                    Rectangle()
//                        .fill(.ultraThinMaterial)
//                        .ignoresSafeArea()
//
//                    /// Main Content Here
//                    VStack(spacing: 0) {
//                        /// Top Bar
//                        TopBar(
//                            tabManager: tabManager,
//                            showSidebar: $showSidebar,
//                            showAdvancedVideo: $showAdvancedVideo,
//                            searchPreference: $searchPreference,
//                            searchSuggestions: $searchSuggestions,
//                            addressBarText: $addressBarText,
//                            isAddressBarFocused: $isAddressBarFocused,
//                            onScreenshot: onScreenshot,
//                        )
//                        .environment(defaultsManager)
//
//                        if searchSuggestions.isEmpty {
//                            /// Web View
//                            BrowserSplitLayout {
//                                if let activeTab = tabManager.activeTab {
//                                    BrowserContentView(
//                                        tab: activeTab,
//                                        showAdvancedVideo: showAdvancedVideo
//                                    )
//
//                                    if let splitTab = tabManager.splitTab {
//                                        BrowserContentView(
//                                            tab: splitTab,
//                                            showAdvancedVideo: showAdvancedVideo
//                                        )
//                                    }
//                                }
//                            }
//                        } else {
//                            SearchSuggestionsList(
//                                searchSuggestions: searchSuggestions,
//                                faviconService: faviconService,
//                                onSearch: searchSuggestion
//                            )
//                        }
//                    }
//                } sidebar: {
//                    SidebarView(
//                        showSidebar: $showSidebar,
//                        showIntelligence: $showIntelligence,
//                        tabManager: tabManager,
//                        faviconService: faviconService
//                    )
//                    .environment(passkeyService)
//                    .environment(defaultsManager)
//                }
//                if showIntelligence, let activeTab = tabManager.activeTab {
//                    IntelligenceView(currentTab: activeTab)
//                }
//            }
//
//            if let imageToSave {
//                SavePhotosUI(
//                    imageToSave: imageToSave,
//                    error: $error,
//                    showError: $showError,
//                    onFinished: { self.imageToSave = nil }
//                )
//            }
//        }
//        .onChange(of: tabManager.splitTabID) { _, newValue in
//            /// if we dont have a split value set dont show a video player
//            if newValue == nil {
//                showAdvancedVideo = false
//            }
//        }
//        .onChange(of: scenePhase) { _, phase in
//            switch phase {
//            case .active:
//                passkeyService.refreshAuthorizationState()
//            case .background:
//                tabManager.saveTabs()
//                Task { await MicrosoftSessionStore.shared.saveSnapshot() }
//            default:
//                break
//            }
//        }
//        .alert(isPresented: $showError) {
//            Alert(
//                title: Text("Error"),
//                message: Text("\(error, default: "Unknown Error")")
//            )
//        }
    }

    private func onScreenshot() {
        switch searchPreference {
        case .activeTab:
            tabManager.activeTab?.webView.takeSnapshot(with: .none, completionHandler: save)
        case .splitTab:
            tabManager.splitTab?.webView.takeSnapshot(with: .none, completionHandler: save)
        }
    }

    private func save(_ image: UIImage?, error: (any Error)?) {
        if let error {
            self.error = error.localizedDescription
            self.showError = true
            return
        }
        guard let image else {
            self.error = "No image to save."
            self.showError = true
            return
        }

        self.imageToSave = image
    }
}

private struct ComfyPortalBackground: View {
    var body: some View {
        ZStack {
            GeometryReader { geometry in
                ZStack {
                    Circle()
                        .fill(Color(hex: "#26362E")!)
                        .frame(width: 200, height: 200)
                        .position(x: geometry.size.width - 20, y: 100)

                    Circle()
                        .fill(Color(hex: "#26362E")!)
                        .frame(width: 200, height: 200)
                        .position(x: 50, y: geometry.size.height - 50)
                }
            }

            Rectangle()
                .fill(.ultraThinMaterial)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea()

            imageView
        }
    }

    private var imageView: some View {
        GeometryReader { geo in
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Image("ComfyPortalIcon")
                        .resizable()
                        .frame(width: geo.size.width / 2, height: geo.size.width / 2)
                    Spacer()
                }
                .padding(.bottom)
                Spacer()
            }
        }
    }
}
