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
    @State private var showSidebar = false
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
                        showSidebar: $showSidebar
                    )

                    /// Web View
                    if let activeTab = tabManager.activeTab {
                        BrowserContentView(tab: activeTab)
                        if let splitTab = tabManager.splitTab {
                            Rectangle()
                                .fill(Color(.separator))
                                .frame(maxWidth: .infinity)
                                .frame(height: 3)
                            BrowserContentView(tab: splitTab)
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
            }
            if showIntelligence, let activeTab = tabManager.activeTab {
                IntelligenceView(currentTab: activeTab)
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
