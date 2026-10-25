//
//  RegularTabsTopBarContainer.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/19/26.
//

import SwiftUI

struct RegularTabsTopBarNSContainer: NSViewRepresentable {
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    @Binding var isSearchFieldFocused: Bool

    /// when we hover over a a tab for > 0.5 seconds we'll show info about the tab
    let onHoverAreaForTab: (HoverTabInfo?) -> Void
}

extension RegularTabsTopBarNSContainer {
    func makeNSView(context: Context) -> RegularTabsTopBarView {
        let selectedTabBackgroundColor: Color
        if let target = tabManager.activeTab, let nsColor = target.dominantColorInPage {
            selectedTabBackgroundColor = Color(nsColor: nsColor)
        } else {
            selectedTabBackgroundColor = Color(nsColor: .windowBackgroundColor)
        }

        let v = RegularTabsTopBarView(
            topBarState: .init(
                tabs: tabManager.tabs,
                activeID: tabManager.activeTabID,
                iconColor: tabManager.activeTab?.iconColor,
                selectedTabBackgroundColor: selectedTabBackgroundColor,
                faviconService: faviconService,
                onCloseTab: tabManager.closeTab,
                onClick: { tab in
                    withAnimation(.snappy(duration: 0.1)) {
                        tabManager.switchTo(tab: tab)
                    }
                },
                onPinTab: { tab in
                    tabManager.pinTab(tab)
                },
                onFavoriteTab: { tab in
                    tabManager.favoriteTab(tab)
                },
                onDragLeft: { index in
                    tabManager.moveRegularLeft(index)
                    NSHapticFeedbackManager.defaultPerformer.perform(
                        .generic,
                        performanceTime: .now
                    )
                },
                onDragRight: { index in
                    tabManager.moveRegularRight(index)
                    NSHapticFeedbackManager.defaultPerformer.perform(
                        .generic,
                        performanceTime: .now
                    )
                },
                onHoverAreaForTab: onHoverAreaForTab
            ),
            favoriteState: .init(
                favorites: tabManager.favorites,
                activeID: tabManager.activeTabID,
                iconColor: tabManager.activeTab?.iconColor,
                selectedTabBackgroundColor: selectedTabBackgroundColor,
                faviconService: faviconService,
                onCloseTab: tabManager.closeTab,
                onClick: { tab in
                    withAnimation(.snappy(duration: 0.1)) {
                        tabManager.switchTo(tab: tab)
                    }
                },
                onPinTab: { tab in
//                    tabManager.pinTab(tab)
                },
                onDragLeft: { index in
//                    tabManager.moveRegularLeft(index)
//                    NSHapticFeedbackManager.defaultPerformer.perform(
//                        .generic,
//                        performanceTime: .now
//                    )
                },
                onDragRight: { index in
//                    tabManager.moveRegularRight(index)
//                    NSHapticFeedbackManager.defaultPerformer.perform(
//                        .generic,
//                        performanceTime: .now
//                    )
                },
                onHoverAreaForTab: onHoverAreaForTab
            )
        )
        return v
    }
}

extension RegularTabsTopBarNSContainer {
    func updateNSView(_ nsView: RegularTabsTopBarView, context: Context) {

        let selectedTabBackgroundColor: Color
        if let target = tabManager.activeTab, let nsColor = target.dominantColorInPage {
            selectedTabBackgroundColor = Color(nsColor: nsColor)
        } else {
            selectedTabBackgroundColor = Color(nsColor: .windowBackgroundColor)
        }

        let tabCountChanged = nsView.state.tabs.count != tabManager.tabs.count
        let favoriteCountChanged = nsView.favoriteState.favorites.count != tabManager.favorites.count

        nsView.state.tabs = tabManager.tabs
        nsView.state.activeID = tabManager.activeTabID
        nsView.state.iconColor = tabManager.activeTab?.iconColor
        nsView.state.selectedTabBackgroundColor = selectedTabBackgroundColor

        nsView.favoriteState.favorites = tabManager.favorites
        nsView.favoriteState.activeID = tabManager.activeTabID
        nsView.favoriteState.iconColor = tabManager.activeTab?.iconColor
        nsView.favoriteState.selectedTabBackgroundColor = selectedTabBackgroundColor

        if tabCountChanged || favoriteCountChanged {
            nsView.invalidateIntrinsicContentSize()
        }
        nsView.changeTabBackgroundIfNeeded()
        // Keep layout (and reads of hosted row models) outside SwiftUI's
        // observation tracking for this representable update.
        nsView.needsLayout = true
    }
}
