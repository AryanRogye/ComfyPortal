//
//  TopTabContainer.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/15/26.
//

import SwiftUI

/// Container for the TopTabBar, we set its leading padding to 90 so it doesnt
/// clash with the traffic lights
struct TopTabContainer: View {
    @Environment(WindowCoordinator.self) private var windowCoordinator

    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    @Binding var isSearchFieldFocused: Bool

    /// when we hover over a a tab for > 0.5 seconds we'll show info about the tab
    let onHoverAreaForTab: (HoverTabInfo?) -> Void

    var body: some View {
        HStack {
            addButton
            aiButton
            NSTopBarContainer(
                tabManager: tabManager,
                faviconService: faviconService,
                isSearchFieldFocused: $isSearchFieldFocused,
                onHoverAreaForTab: onHoverAreaForTab
            )
        }
        .padding(.leading, 90)
        .frame(height: 50)
        .background(Color(hex: "#E0E0E0")!)
    }

    // MARK: - Tab Button
    private var addButton: some View {
        VStack(spacing: 0) {
            Color.clear
                .frame(width: 0, height: 3.5)
            Button(action: {
                tabManager.addTab(switchTo: true)
                isSearchFieldFocused = true
            }) {
                HoverBackground(outerColor: .clear) {
                    Image(systemName: "plus")
                        .frame(width: 35, height: 35)
                        .foregroundStyle(.primary)
                        .fontWeight(.medium)
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - AI Button
    @ViewBuilder
    private var aiButton: some View {
        if let activeTab = tabManager.activeTab, let url = activeTab.currentURL, let host = url.host, host.contains("outlook") {
            Button {
                activeTab.showAISidebar = true
            } label: {
                Image("ai")
                    .resizable()
                    .renderingMode(.template)
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                    .foregroundStyle(.primary)
                    .fontWeight(.medium)
            }
            .buttonStyle(.plain)
            .transition(.opacity)
        }
    }
}

private struct NSTopBarContainer: NSViewRepresentable {
    @Environment(WindowCoordinator.self) private var windowCoordinator

    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    @Binding var isSearchFieldFocused: Bool

    /// when we hover over a a tab for > 0.5 seconds we'll show info about the tab
    let onHoverAreaForTab: (HoverTabInfo?) -> Void

}

extension NSTopBarContainer {
    func makeNSView(context: Context) -> TopTabBarView {
        let activeIndex = tabManager.tabs.firstIndex(where: { $0.id == tabManager.activeTabID }) ?? 0

        let selectedTabBackgroundColor: Color
        if let target = tabManager.activeTab, let nsColor = target.dominantColorInPage {
            selectedTabBackgroundColor = Color(nsColor: nsColor)
        } else {
            selectedTabBackgroundColor = .white
        }

        let v = TopTabBarView(
            topBarState: .init(
                tabs: tabManager.tabs,
                activeIndex: activeIndex,
                iconColor: tabManager.activeTab?.iconColor,
                selectedTabBackgroundColor: selectedTabBackgroundColor,
                faviconService: faviconService,
                onCloseTab: tabManager.closeTab,
                onClick: { tab in
                    withAnimation(.snappy(duration: 0.1)) {
                        tabManager.switchTo(tab: tab)
                    }
                },
                onHoverAreaForTab: onHoverAreaForTab
            )
        )
        return v
    }
}

extension NSTopBarContainer {
    func updateNSView(_ nsView: TopTabBarView, context: Context) {

        let selectedTabBackgroundColor: Color
        if let target = tabManager.activeTab, let nsColor = target.dominantColorInPage {
            selectedTabBackgroundColor = Color(nsColor: nsColor)
        } else {
            selectedTabBackgroundColor = .white
        }

        nsView.state.tabs = tabManager.tabs
        nsView.state.activeIndex = tabManager.tabs.firstIndex(where: { $0.id == tabManager.activeTabID }) ?? 0
        nsView.state.iconColor = tabManager.activeTab?.iconColor
        nsView.state.selectedTabBackgroundColor = selectedTabBackgroundColor
        nsView.layout()
        nsView.changeTabBackgroundIfNeeded()
    }
}

enum TabLayoutMath {
    static let maxWidth: CGFloat = 180
    static let padding: CGFloat = 6
    static let minCap: CGFloat = 30

    static func tabWidths(
        availableWidth: CGFloat,
        tabCount: Int,
        activeIndex: Int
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
        let activeInRemaining = activeIndex >= shrunkCount && activeIndex < tabCount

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
