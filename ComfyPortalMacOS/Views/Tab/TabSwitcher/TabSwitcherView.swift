//
//  TabSwitcherView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/22/26.
//

import SwiftUI

struct TabSwitcherView: View {

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var theme: Constants.Theme {
        Constants.Theme(colorScheme)
    }

    @Bindable var tabManager: TabManager

    /// Spacing Around All Windows
    var spacingAround: CGFloat { 6 }

    /// Spacing Windows Vertically and Horizontally
    var spacing: CGFloat { 0 }

    /// Card WxH
    var cardWidth: CGFloat { 260 }
    var cardHeight: CGFloat { (cardWidth - 4) * 10 / 16 }

    var columns: [GridItem] {
        Array(
            repeating: GridItem(.fixed(cardWidth), spacing: spacing),
            count: max(1, min(tabManager.tabSwitcher.tabsSwitchedTo.count, 4))
        )
    }

    @Namespace private var selectionAnimation

    var body: some View {
        LazyVGrid(columns: columns, spacing: 0) {
            ForEach(
                Array(tabManager.tabSwitcher.tabsSwitchedTo.enumerated()),
                id: \.element.id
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
        .fixedSize(horizontal: true, vertical: false)
        .padding(spacingAround)
        .animation(
            reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86),
            value: tabManager.tabSwitcher.tabSwitcherIndex
        )
        .background {
            RoundedRectangle(cornerRadius: 22)
                .fill(.black.opacity(0.8))
        }
        .padding(.horizontal, 32)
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
    @Previewable @State var whatsNewManager = WhatsNewManager()

    ZStack {

        ForEach(tabManager.tabs, id: \.id) { tab in
            BrowserContentView(
                tabManager: tabManager,
                comfyPortalVM: comfyPortalVM,
                passwordManager: passwordManager,
                webDownloadManager: webDownloadManager,
                blockStatsStore: blockStatsStore,
                tab: tab.webViewModel,
                faviconService: faviconService,
                whatsNewManager: whatsNewManager,
                onFinishDownload: { point, url in
                },
                didJustShiftClickOver: { config in }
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

