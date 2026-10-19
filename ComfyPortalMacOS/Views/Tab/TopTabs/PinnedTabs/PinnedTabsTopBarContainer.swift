//
//  PinnedTabsTopBarContainer.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/19/26.
//

import SwiftUI

struct PinnedTabsTopBarContainer: NSViewRepresentable {
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    @Binding var isSearchFieldFocused: Bool

    /// when we hover over a a tab for > 0.5 seconds we'll show info about the tab
    let onHoverAreaForTab: (HoverTabInfo?) -> Void
}

extension PinnedTabsTopBarContainer {
    func makeNSView(context: Context) -> TopPinnedTabBarView {
        let v = TopPinnedTabBarView(
            state: .init(
                pinnedTabs: tabManager.pinnedTabs
            )
        )

        return v
    }
}

extension PinnedTabsTopBarContainer {
    func updateNSView(_ nsView: TopPinnedTabBarView, context: Context) {
        nsView.state.pinnedTabs = tabManager.pinnedTabs

        nsView.invalidateIntrinsicContentSize()
        nsView.layout()
    }
}


enum PinnedTabLayoutMath {
    static let padding: CGFloat = 6
    static let width: CGFloat = 30

    public static func determineWidthForPinnedTabs(
        withCount count: Int
    ) -> CGFloat {
        return CGFloat(count) * (width + padding)
    }
}
