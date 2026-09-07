//
//  PortalView.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI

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

    var body: some View {
        VStack(spacing: 0) {
            PortalContainer(showSidebar: $showSidebar) {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .ignoresSafeArea()

                /// Main Content Here
                VStack(spacing: 0) {
                    /// Top Bar
                    TopBar(
                        tabManager: tabManager,
                        showSidebar: $showSidebar,
                        showAdvancedVideo: $showAdvancedVideo
                    )
                    .environment(defaultsManager)

                    /// Web View
                    BrowserSplitLayout {
                        if let activeTab = tabManager.activeTab {
                            BrowserContentView(
                                tab: activeTab,
                                showAdvancedVideo: showAdvancedVideo
                            )
                            if let splitTab = tabManager.splitTab {
                                BrowserContentView(
                                    tab: splitTab,
                                    showAdvancedVideo: showAdvancedVideo
                                )
                            }
                        }
                    }
                }
            } sidebar: {
                SidebarView(
                    showSidebar: $showSidebar,
                    showIntelligence: $showIntelligence,
                    tabManager: tabManager,
                    faviconService: faviconService
                )
                .environment(passkeyService)
                .environment(defaultsManager)
            }
            if showIntelligence, let activeTab = tabManager.activeTab {
                IntelligenceView(currentTab: activeTab)
            }
        }
        .onChange(of: tabManager.splitTabID) { _, newValue in
            /// if we dont have a split value set dont show a video player
            if newValue == nil {
                showAdvancedVideo = false
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                passkeyService.refreshAuthorizationState()
            case .background:
                tabManager.saveTabs()
            default:
                break
            }
        }
    }
}
