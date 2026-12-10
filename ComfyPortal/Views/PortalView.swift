//
//  PortalView.swift
//  ComfyPortal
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

    @State private var showAdvancedVideo = false
    @Environment(\.scenePhase) private var scenePhase

    @State private var searchSuggestions: [SearchSuggestion] = []
    @State private var isShowingAllTabs: Bool = false
    @State private var sizing = TabBarSizing()

    var body: some View {
        ZStack(alignment: .top) {
            ComfyPortalBackground()

            if let activeTab = tabManager.activeTab {
                WebViewViews(
                    faviconService: faviconService,
                    tabs: tabManager.tabs.map(\.webViewModel),
                    activeTab: activeTab,
                    isShowingAllTabs: isShowingAllTabs,
                    onCloseTab: { tab in
                        tabManager.close(tab: tab)
                        if tabManager.tabs.isEmpty {
                            withAnimation(.spring) {
                                isShowingAllTabs = false
                            }
                        }
                    },
                    onSelectTab: { tab in
                        withAnimation(.spring) {
                            tabManager.switchTo(tab)
                            isShowingAllTabs = false
                        }
                    }
                )
                .ignoresSafeArea(.all, edges: .bottom)
                .simultaneousGesture(
                    TapGesture().onEnded {
                        sizing.collapseTabView()
                    }
                )
            }

            ComfyPortalTabBar(
                tabManager: tabManager,
                faviconService: faviconService,
                sizing: sizing,
                isShowingAllTabs: $isShowingAllTabs,
                searchSuggestions: $searchSuggestions
            )
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                passkeyService.refreshAuthorizationState()
            case .background:
                tabManager.saveTabs()
                Task { await MicrosoftSessionStore.shared.saveSnapshot() }
            default:
                break
            }
        }
    }
}
