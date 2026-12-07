//
//  PinnedTabsTopBarContainer.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/19/26.
//

import SwiftUI

struct PinnedTabsTopBarNSContainer: NSViewRepresentable {
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    let dragController: TopTabsDragController

    /// when we hover over a a tab for > 0.5 seconds we'll show info about the tab
    let onHoverAreaForTab: (HoverTabInfo?) -> Void
}

extension PinnedTabsTopBarNSContainer {
    func makeNSView(context: Context) -> PinnedTabsTopBarView {
        let selectedTabBackgroundColor: Color
        if let target = tabManager.activeTab, let nsColor = target.dominantColorInPage {
            selectedTabBackgroundColor = Color(nsColor: nsColor)
        } else {
            selectedTabBackgroundColor = .white
        }

        let v = PinnedTabsTopBarView(
            state: .init(
                pinnedTabs: tabManager.pinnedTabs,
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
                onHibernate: { tab in
                    tabManager.hibernate(tab)
                },
                onUnPinTab: { tab in
                    tabManager.unPinTab(tab)
                },
                onDragLeft: { index in
                    tabManager.movePinnedLeft(index)
                    HapticManager.shared.weakHaptic()
                },
                onDragRight: { index in
                    tabManager.movePinnedRight(index)
                    HapticManager.shared.weakHaptic()
                },
                onBeginDrag: { [dragController] tab, event in
                    dragController.beginDrag(tabID: tab.id, in: .pinned, with: event)
                },
                onHoverAreaForTab: onHoverAreaForTab,
                onSplitTab: { tab in
                    tabManager.splitTab(tab)
                },
                onDuplicateTab: { tab in
                    tabManager.duplicateTab(tab)
                },
                onReturnToPinned: { tab in
                    tabManager.returnToPinned(tab)
                }
            )
        )
        dragController.pinnedBar = v
        dragController.tabManager = tabManager

        return v
    }
}

extension PinnedTabsTopBarNSContainer {
    func updateNSView(_ nsView: PinnedTabsTopBarView, context: Context) {
        let selectedTabBackgroundColor: Color
        if let target = tabManager.activeTab, let nsColor = target.dominantColorInPage {
            selectedTabBackgroundColor = Color(nsColor: nsColor)
        } else {
            selectedTabBackgroundColor = .white
        }

        nsView.state.pinnedTabs = tabManager.pinnedTabs
        nsView.state.activeID = tabManager.activeTabID
        nsView.state.iconColor = tabManager.activeTab?.iconColor
        nsView.state.selectedTabBackgroundColor = selectedTabBackgroundColor

        nsView.invalidateIntrinsicContentSize()
        nsView.changeTabBackgroundIfNeeded()
        nsView.layout()
    }
}


enum PinnedTabLayoutMath {
    public static let padding: CGFloat = 6
    static let verticalInset: CGFloat = 0
    static let extraTopInset: CGFloat = 6
    static let extraBottomInset:CGFloat = 9
    static let width: CGFloat = 30

    public static func tabWidths(
        tabCount: Int,
    ) -> [CGFloat] {
        guard tabCount > 0 else { return [] }
        return Array(repeating: width + padding, count: tabCount)
    }

    public static func determineWidthForPinnedTabs(
        withCount count: Int
    ) -> CGFloat {
        /// add padding to the left and right
        return CGFloat(count) * (width + padding)
    }
}
