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

    @Environment(\.colorScheme) private var colorScheme

    private var theme: Constants.Theme {
        Constants.Theme(colorScheme)
    }

    let height: CGFloat
    @Bindable var tabManager: TabManager
    @Bindable var defaultsManager: DefaultsManager
    @Bindable var faviconService: FaviconService

    /// when we hover over a a tab for > 0.5 seconds we'll show info about the tab
    let onHoverAreaForTab: (HoverTabInfo?) -> Void

    @State private var dragController = TopTabsDragController()

    var body: some View {
        HStack(spacing: 0) {
            PinnedTabsTopBarNSContainer(
                tabManager: tabManager,
                faviconService: faviconService,
                dragController: dragController,
                onHoverAreaForTab: onHoverAreaForTab
            )
            .padding(.trailing, 4)

            if !tabManager.pinnedTabGroups.isEmpty {
                PinnedTabGroupsTopBarNSContainer(
                    tabManager: tabManager,
                    faviconService: faviconService,
                    dragController: dragController,
                    onHoverAreaForTab: onHoverAreaForTab
                )
                .padding(.trailing, 4)
            }

            RegularTabsTopBarNSContainer(
                tabManager: tabManager,
                faviconService: faviconService,
                isInactiveTabBackgroundVisible: defaultsManager.isInactiveTabBackgroundVisible,
                dragController: dragController,
                onHoverAreaForTab: onHoverAreaForTab
            )
            addButton
                .padding(.trailing, 8)
                .padding(.leading, 4)
                .padding(.top, 2)
        }
        .padding(.leading, 80)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: height)
        .background(TabBarWindowDragArea())
    }

    // MARK: - Tab Button
    private var addButton: some View {
        Button(action: {
            tabManager.addTab(switchTo: true)
        }) {
            HoverBackground(
                cornerRadius: 14,
                innerColor: .black.opacity(0.1),
                inactiveStrokeColor: .gray.opacity(0.2),
                lineWidth: 1.3
            ) {
                Image(systemName: "plus")
                    .frame(width: 36, height: 36)
                    .foregroundStyle(.primary)
                    .fontWeight(.medium)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("newTabButton")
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


/// Allows the user to drag the window by clicking and dragging
/// the empty space in the tab bar.
private struct TabBarWindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> TabBarWindowDragView { TabBarWindowDragView() }
    func updateNSView(_ nsView: TabBarWindowDragView, context: Context) {}
}

final class TabBarWindowDragView: NSView {}

#Preview {
    VStack {
        TopTabContainer(
            height: 40,
            tabManager: TabManager(),
            defaultsManager: DefaultsManager(),
            faviconService: FaviconService(),
        ) { info in
        }
        .padding(.leading, -75)
    }
    .frame(width: 800, height: 500)
}
