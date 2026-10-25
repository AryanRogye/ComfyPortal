//
//  RegularTabsTopBarContainer.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/19/26.
//

import SwiftUI

struct RegularTabsTopBarContainer: NSViewRepresentable {
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    @Binding var isSearchFieldFocused: Bool

    /// when we hover over a a tab for > 0.5 seconds we'll show info about the tab
    let onHoverAreaForTab: (HoverTabInfo?) -> Void

}

extension RegularTabsTopBarContainer {
    func makeNSView(context: Context) -> TopRegularTabBarView {
        let selectedTabBackgroundColor: Color
        if let target = tabManager.activeTab, let nsColor = target.dominantColorInPage {
            selectedTabBackgroundColor = Color(nsColor: nsColor)
        } else {
            selectedTabBackgroundColor = Color(nsColor: .windowBackgroundColor)
        }

        let v = TopRegularTabBarView(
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
                favorites: tabManager.favorites
            )
        )
        return v
    }
}

extension RegularTabsTopBarContainer {
    func updateNSView(_ nsView: TopRegularTabBarView, context: Context) {

        let selectedTabBackgroundColor: Color
        if let target = tabManager.activeTab, let nsColor = target.dominantColorInPage {
            selectedTabBackgroundColor = Color(nsColor: nsColor)
        } else {
            selectedTabBackgroundColor = Color(nsColor: .windowBackgroundColor)
        }

        let tabCountChanged = nsView.state.tabs.count != tabManager.tabs.count
        let favoriteCountChanged = nsView.favoriteState.favorites.count != tabManager.favorites.count

        nsView.state.tabs = tabManager.tabs
        nsView.favoriteState.favorites = tabManager.favorites
        nsView.state.activeID = tabManager.activeTabID
        nsView.state.iconColor = tabManager.activeTab?.iconColor
        nsView.state.selectedTabBackgroundColor = selectedTabBackgroundColor

        if tabCountChanged || favoriteCountChanged {
            nsView.invalidateIntrinsicContentSize()
        }
        nsView.changeTabBackgroundIfNeeded()
        // Keep layout (and reads of hosted row models) outside SwiftUI's
        // observation tracking for this representable update.
        nsView.needsLayout = true
    }
}

enum RegularTabLayoutMath {
    static let maxWidth: CGFloat = 180
    static let padding: CGFloat = 6
    static let minCap: CGFloat = 30

    static func determineWidthForRegularTabs(
        withCount count: Int,
    ) -> CGFloat {
        CGFloat(count) * (maxWidth + padding)
    }

    static func tabWidths(
        availableWidth: CGFloat,
        tabCount: Int,
        activeIndex: Int?
    ) -> [CGFloat] {
        guard tabCount > 0 else { return [] }

        let full = maxWidth + padding
        let requiredWidth = CGFloat(tabCount) * full

        /// everything fits at full size
        if requiredWidth <= availableWidth {
            return Array(repeating: full, count: tabCount)
        }

        /// best min width for inactive tabs while the active one keeps full width
        let inactiveCount = CGFloat(max(tabCount - 1, 1))
        let availableForInactive = availableWidth - full
        let fittingMinWidth = (availableForInactive / inactiveCount) - padding
        let minWidth = min(minCap, max(0, fittingMinWidth))

        /// how many leading tabs have to be shrunk to min before the rest can be full
        var shrunkCount = 0
        var totalWidth = requiredWidth
        while totalWidth > availableWidth && shrunkCount < tabCount {
            if shrunkCount != activeIndex {
                totalWidth -= (maxWidth - minWidth)
            }
            shrunkCount += 1
        }

        var widths: [CGFloat] = []
        widths.reserveCapacity(tabCount)

        /// shrunk group: min width, except the active tab
        for i in 0..<shrunkCount {
            widths.append(i == activeIndex ? full : minWidth + padding)
        }

        /// remaining group: split what's left, reserving room for the active tab
        let remainingTabs = tabCount - shrunkCount
        guard remainingTabs > 0 else { return widths }

        let remainingWidth = availableWidth - widths.reduce(0, +)
        let activeInRemaining = activeIndex.map {
            $0 >= shrunkCount && $0 < tabCount
        } ?? false

        let flexibleCount = CGFloat(activeInRemaining ? remainingTabs - 1 : remainingTabs)
        let availableForFlexible = activeInRemaining ? remainingWidth - full : remainingWidth

        let dynamicWidth = flexibleCount > 0 ? availableForFlexible / flexibleCount : full
        let clamped = min(max(dynamicWidth, minWidth + padding), full)

        for i in shrunkCount..<tabCount {
            widths.append(i == activeIndex ? full : clamped)
        }
        return widths
    }
}
