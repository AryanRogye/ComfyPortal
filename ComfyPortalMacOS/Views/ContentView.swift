//
//  ContentView.swift
//  ComfyPortalMacOS
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI
import Defaults

struct ContentView: View {

    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService

    @State private var isSearchOverlayVisible: Bool = false
    @State private var isSearchFieldFocused: Bool = false
    @State private var search: String = ""
    @State private var searchSuggestions: [SearchSuggestion] = []

    @Default(.searchEngine)
    private var searchEngine

    var body: some View {
        VStack(spacing: 0) {
            TabView(tabManager: tabManager, faviconService: faviconService)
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
        .ignoresSafeArea(edges: .top)
        .windowTitlebarArea(
            moveRight: 5,
            moveDown: 10,
            shouldShowContent: .constant(true),
            shouldHideTrafficLights: .constant(false),
            content: { }
        )
    }
}
