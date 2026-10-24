//
//  TabSwitcherView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/22/26.
//

import SwiftUI

struct TabSwitcherView: View {

    @Environment(\.colorScheme) private var colorScheme

    private var theme: Constants.Theme {
        Constants.Theme(colorScheme)
    }

    @Bindable var tabManager: TabManager

    /// Spacing Around All Windows
    var spacingAround: CGFloat { 6 }

    /// Spacing Windows Vertically and Horizontally
    var spacing: CGFloat { 0 }

    /// Card WxH
    var cardWidth: CGFloat { 205 }
    var cardHeight: CGFloat { 165 }

    var columns: [GridItem] {
        [
            GridItem(
                .adaptive(minimum: cardWidth),
                spacing: spacing
            )
        ]
    }

    @Namespace private var selectionAnimation

    var body: some View {
        Text("Tabs: \(tabManager.tabSwitcher.tabsSwitchedTo.count)")
            .foregroundStyle(.white)
        LazyVGrid(columns: columns, spacing: 0) {
            ForEach(
                Array(tabManager.tabSwitcher.tabsSwitchedTo.enumerated()),
                id: \.offset
            ) { index, tab in
                WindowCard(
                    tab: tab,
                    selected: tabManager.tabSwitcher.tabSwitcherIndex == index,
                    cardHeight: cardHeight,
                    selectionNamespace: selectionAnimation
                )
                .accessibilityLabel("Tab \(index + 1) of \(tabManager.tabSwitcher.tabsSwitchedTo.count)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tabSwitcher")
        .accessibilityLabel("Tab switcher, \(tabManager.tabSwitcher.tabsSwitchedTo.count) tabs")
        .padding(spacingAround)
        .animation(.spring, value: tabManager.tabSwitcher.tabsSwitchedTo)
        .background {
            RoundedRectangle(cornerRadius: 22)
                .fill(.black)
        }
        .padding(.horizontal, 300)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview {
    @Previewable @State var tabManager = TabManager()
    @Previewable @State var comfyPortalVM = ComfyPortalViewModel()
    @Previewable @State var faviconService = FaviconService()
    @Previewable @State var passwordManager = PasswordManager()
    @Previewable @State var webDownloadManager = WebDownloadManager()
    @Previewable @State var blockStatsStore = BlockStatsStore()

    ZStack {

        ForEach(tabManager.tabs, id: \.id) { tab in
            BrowserContentView(
                tabManager: tabManager,
                passwordManager: passwordManager,
                webDownloadManager: webDownloadManager,
                blockStatsStore: blockStatsStore,
                tab: tab.webViewModel,
                onFinishDownload: { point, url in
                }
            )
        }

        TabSwitcherView(tabManager: tabManager)
            .task {
                let urls = [
                    "https://www.apple.com",
                    "https://www.google.com",
                    "https://www.github.com",
                    "https://www.reddit.com",
                ]

                for url in urls {
                    tabManager.addTab(switchTo: true, loadingUrl: URL(string: url)!)
                    try? await Task.sleep(for: .seconds(0.3))
                }
                tabManager.tabSwitcher.loadTabSwitchImageIfNeeded(
                    regularTabs: tabManager.tabs,
                    pinnedTabs: tabManager.pinnedTabs,
                    activeRawTab: tabManager.activeRawTab,
                ) {
                    Task {
                        while true {
                            try? await Task.sleep(for: .seconds(1))
                            tabManager.tabSwitcher.nextTabSwitcher()
                        }
                    }
                }
            }
    }
    .frame(width: 600, height: 600)
}

