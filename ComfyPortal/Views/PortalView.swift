//
//  PortalView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI
import SearchAutoComplete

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

    var toolbarBackground: Color {
        if let activeTab = tabManager.activeTab, let color = activeTab.dominantColorInPage {
            return Color(uiColor: color)
        }
        return .clear
    }

    var body: some View {
        ZStack {
            ComfyPortalBackground()
            ZStack(alignment: .top) {

                if let activeTab = tabManager.activeRawTab {
                    WebViewViews(
                        faviconService: faviconService,
                        tabs: tabManager.tabs,
                        activeTab: activeTab,
                        isShowingAllTabs: $isShowingAllTabs,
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
                .ignoresSafeArea(.container, edges: .trailing)
                .environment(defaultsManager)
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
            .background(alignment: .trailing) {
                ZStack {
                    GeometryReader { geo in
                        let inset = geo.safeAreaInsets.trailing

                        toolbarBackground
                            .frame(width: inset)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .offset(x: inset)
                            .ignoresSafeArea(.container, edges: .vertical)
                    }
                    GeometryReader { geo in
                        if geo.safeAreaInsets.trailing > 0 {
                            toolbarBackground
                                .frame(height: 70)
                                .frame(maxWidth: .infinity)
                                .ignoresSafeArea(.container, edges: .bottom)
                                .frame(maxHeight: .infinity, alignment: .bottom)
                                .allowsHitTesting(false)
                        }
                    }
                }
            }
        }
    }
}
