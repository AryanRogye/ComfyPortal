//
//  PortalView.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI

/// Main screen: full-bleed web view + tab bar + navigation toolbar.
struct PortalView: View {

    @State private var faviconService = FaviconService()
    @State private var tabManager = TabManager()
    @State private var showSidebar = false

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        SidebarContainer(showSidebar: $showSidebar) {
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
                }
            }
        } sidebar: {
            SidebarView(tabManager: tabManager, faviconService: faviconService)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                tabManager.saveTabs()
            }
        }
    }
}
