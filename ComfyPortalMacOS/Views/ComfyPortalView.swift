//
//  ComfyPortalView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/5/26.
//

import SwiftUI
import Defaults

struct ComfyPortalView: View {
    @Bindable var tabManager: TabManager
    @Bindable var comfyPortalVM: ComfyPortalViewModel
    @Bindable var faviconService: FaviconService

    @State private var isSearchOverlayVisible: Bool = false
    @State private var isSearchFieldFocused: Bool = false
    @State private var search: String = ""
    @State private var searchSuggestions: [SearchSuggestion] = []

    @Default(.searchEngine)
    private var searchEngine

    var isShowingAISidebar: Bool {
        if let activeTab = tabManager.activeTab, let url = activeTab.currentURL, let host = url.host, host.contains("outlook"), activeTab.showAISidebar {
            return true
        }
        return false
    }

    var target: any Tab? {
        tabManager.activeRawTab
    }

    //    #EBEBEB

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
                        TabView(
                            tabManager: tabManager,
                            faviconService: faviconService,
                        )
                    }
                    SearchView(
                        tabManager: tabManager,
                    )
                    if let activeTab = tabManager.activeTab {
                        BrowserContentView(
                            tab: activeTab,
                        )
                    } else {
                        Text("No Active Tab")
                    }
                }
            }
            if isShowingAISidebar, let target {
                AIChatView(target: target)
            }
        }
    }

}
