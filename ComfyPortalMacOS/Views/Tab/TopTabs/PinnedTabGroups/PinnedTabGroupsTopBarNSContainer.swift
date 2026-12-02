//
//  PinnedTabGroupsTopBarNSContainer.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/2/26.
//

import SwiftUI

struct PinnedTabGroupsTopBarNSContainer: NSViewRepresentable {
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    let dragController: TopTabsDragController

    /// when we hover over a a tab for > 0.5 seconds we'll show info about the tab
    let onHoverAreaForTab: (HoverTabInfo?) -> Void
}

extension PinnedTabGroupsTopBarNSContainer {
    func makeNSView(context: Context) -> PinnedTabGroupsTopBarView {
        let v = PinnedTabGroupsTopBarView(
            state: .init(
                groups: tabManager.pinnedTabGroups,
                activeID: tabManager.activeTabID,
                iconColor: tabManager.activeTab?.iconColor,
                selectedTabBackgroundColor: selectedTabBackgroundColor(),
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
                onToggleGroup: { groupID in
                    withAnimation(.snappy(duration: 0.25)) {
                        tabManager.togglePinnedTabGroupExpansion(withID: groupID)
                    }
                },
                onMakeGroupMenu: { groupID in
                    PinnedTabGroupMenus.makeMenuForGroup(withID: groupID, tabManager: tabManager)
                },
                onMakeGroupMenuItems: { tab in
                    PinnedTabGroupMenus.makeItemsForPinnedTab(tab, tabManager: tabManager)
                },
                onDragLeft: { groupID, index in
                    tabManager.movePinnedGroupTabLeft(inGroupWithID: groupID, index)
                    HapticManager.shared.weakHaptic()
                },
                onDragRight: { groupID, index in
                    tabManager.movePinnedGroupTabRight(inGroupWithID: groupID, index)
                    HapticManager.shared.weakHaptic()
                },
                onBeginDrag: { [dragController] tab, event in
                    guard case .pinnedGroup(let groupID) = tabManager.location(ofTabWithID: tab.id) else { return }
                    dragController.beginDrag(tabID: tab.id, in: .pinnedGroup(groupID), with: event)
                },
                onHoverAreaForTab: onHoverAreaForTab
            )
        )
        dragController.groupsBar = v
        dragController.tabManager = tabManager

        return v
    }

    func updateNSView(_ nsView: PinnedTabGroupsTopBarView, context: Context) {
        nsView.state.groups = tabManager.pinnedTabGroups
        nsView.state.activeID = tabManager.activeTabID
        nsView.state.iconColor = tabManager.activeTab?.iconColor
        nsView.state.selectedTabBackgroundColor = selectedTabBackgroundColor()

        /// a view made again after the last group came back needs to be registered again
        if dragController.groupsBar !== nsView {
            dragController.groupsBar = nsView
        }

        nsView.invalidateIntrinsicContentSize()
        nsView.changeTabBackgroundIfNeeded()
        nsView.layout()
    }

    private func selectedTabBackgroundColor() -> Color {
        if let target = tabManager.activeTab, let nsColor = target.dominantColorInPage {
            return Color(nsColor: nsColor)
        }
        return .white
    }
}

enum PinnedTabGroupLayoutMath {
    static let outerPadding: CGFloat = 4
    static let groupSpacing: CGFloat = 4
    static let chipTextPadding: CGFloat = 12
    static let chipMinWidth: CGFloat = 44
    static let chipMaxWidth: CGFloat = 120
    static let chipVerticalInset: CGFloat = 2
    static let chipFontSize: CGFloat = 12

    /// Same slot width as a tab in the pinned bar
    static var tabWidth: CGFloat {
        PinnedTabLayoutMath.width + PinnedTabLayoutMath.padding
    }

    /// Fits the name, within `chipMinWidth...chipMaxWidth`.
    /// The chip view is inset by 2pt on each side, so that is added back.
    ///
    /// Example: "AI" is short, so it gets `chipMinWidth`.
    static func chipWidth(forName name: String) -> CGFloat {
        let font = NSFont.systemFont(ofSize: chipFontSize, weight: .semibold)
        let textWidth = (name as NSString).size(withAttributes: [.font: font]).width
        let width = ceil(textWidth) + chipTextPadding * 2 + 4
        return min(max(width, chipMinWidth), chipMaxWidth)
    }

    static func segmentWidth(for group: PinnedTabGroup) -> CGFloat {
        chipWidth(forName: group.name) + (group.isExpanded ? CGFloat(group.tabs.count) * tabWidth : 0)
    }

    /// Width of the whole bar, `0` with no groups
    static func totalWidth(for groups: [PinnedTabGroup]) -> CGFloat {
        guard !groups.isEmpty else { return 0 }
        let segments = groups.reduce(0) { $0 + segmentWidth(for: $1) }
        return outerPadding * 2 + segments + groupSpacing * CGFloat(groups.count - 1)
    }
}
