//
//  RegularTabsTopBarContainer.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/19/26.
//

import SwiftUI

struct RegularTabsTopBarNSContainer: NSViewRepresentable {
    @Environment(\.colorScheme) private var colorScheme

    private var newTabPageBackground: Color? {
        if let target = tabManager.activeRawTab, target.webViewModel.isShowingNewTabPage {
            return target.isPrivate
            ? Constants.Theme(colorScheme).newTabPrivateBackground
            : Constants.Theme(colorScheme).newTabBackground
        }
        return nil
    }


    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    let isInactiveTabBackgroundVisible: Bool
    let dragController: TopTabsDragController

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
                isInactiveTabBackgroundVisible: isInactiveTabBackgroundVisible,
                onCloseTab: tabManager.closeTab,
                onClick: { tab in
                    withAnimation(.snappy(duration: 0.1)) {
                        tabManager.switchTo(tab: tab)
                    }
                },
                onPinTab: { tab in
                    tabManager.pinTab(tab)
                },
                onSplitTab: { tab in
                    tabManager.splitTab(tab)
                },
                onUnsplitTab: { tab in
                    tabManager.unsplitTab(tab)
                },
                onDuplicateTab: { tab in
                    tabManager.duplicateTab(tab)
                },
                onDragLeft: { index in
                    tabManager.moveRegularLeft(index)
                    HapticManager.shared.weakHaptic()
                },
                onDragRight: { index in
                    tabManager.moveRegularRight(index)
                    HapticManager.shared.weakHaptic()
                },
                onBeginDrag: { [dragController] tab, event in
                    dragController.beginDrag(tabID: tab.id, in: .regular, with: event)
                },
                onHoverAreaForTab: onHoverAreaForTab
            )
        )
        dragController.regularBar = v
        dragController.tabManager = tabManager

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

        nsView.state.tabs = tabManager.tabs
        nsView.state.activeID = tabManager.activeTabID
        nsView.state.iconColor = tabManager.activeTab?.iconColor
        nsView.state.selectedTabBackgroundColor = newTabPageBackground ?? selectedTabBackgroundColor
        nsView.state.isInactiveTabBackgroundVisible = isInactiveTabBackgroundVisible

        nsView.invalidateIntrinsicContentSize()
        nsView.changeTabBackgroundIfNeeded()
        nsView.layout()
    }
}

enum RegularTabLayoutMath {
    static let maxWidth: CGFloat = 170
    static let padding: CGFloat = 0

    static func determineWidthForRegularTabs(
        withCount count: Int
    ) -> CGFloat {
        CGFloat(count) * (maxWidth + padding)
    }

    static func tabWidths(
        availableWidth: CGFloat,
        tabCount: Int,
        activeIndex: Int?
    ) -> [CGFloat] {
        guard tabCount > 0 else { return [] }

        /// max possible width for a tab
        let full = maxWidth + padding
        /// all tabs width total
        let requiredWidth = CGFloat(tabCount) * full

        /// everything fits at full size
        if requiredWidth <= availableWidth {
            return Array(repeating: full, count: tabCount)
        }

        /// Leave room for a 15pt favicon and 6pt padding on each side before shrinking the active tab.
        if let activeIndex, (0..<tabCount).contains(activeIndex) {
            let compactWidth: CGFloat = 27
            let equalWidth = max(0, availableWidth / CGFloat(tabCount))
            let activeWidth = min(full, max(equalWidth, availableWidth - CGFloat(tabCount - 1) * compactWidth))
            if activeWidth < full {
                let inactiveWidth = min(compactWidth, equalWidth)
                return (0..<tabCount).map { $0 == activeIndex ? activeWidth : inactiveWidth }
            }
        }

        /// best min width for inactive tabs while the active one keeps full width
        let inactiveCount = CGFloat(max(tabCount - 1, 1))
        let availableForInactive = availableWidth - full
        let fittingMinWidth = (availableForInactive / inactiveCount) - padding
        let minWidth = min(maxWidth, max(0, fittingMinWidth))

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
