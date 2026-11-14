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
    @Binding var isSearchFieldFocused: Bool

    /// when we hover over a a tab for > 0.5 seconds we'll show info about the tab
    let onHoverAreaForTab: (HoverTabInfo?) -> Void

    var body: some View {
        HStack(spacing: 0) {
            PinnedTabsTopBarNSContainer(
                tabManager: tabManager,
                faviconService: faviconService,
                isSearchFieldFocused: $isSearchFieldFocused,
                onHoverAreaForTab: onHoverAreaForTab
            )
            .padding(.trailing, 4)

            RegularTabsTopBarNSContainer(
                tabManager: tabManager,
                faviconService: faviconService,
                isSearchFieldFocused: $isSearchFieldFocused,
                isInactiveTabBackgroundVisible: defaultsManager.isInactiveTabBackgroundVisible,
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
    }

    // MARK: - Tab Button
    private var addButton: some View {
        Button(action: {
            tabManager.addTab(switchTo: true)
            isSearchFieldFocused = true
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


#Preview {
    VStack {
        TopTabContainer(
            height: 40,
            tabManager: TabManager(),
            defaultsManager: DefaultsManager(),
            faviconService: FaviconService(),
            isSearchFieldFocused: .constant(false)
        ) { info in
        }
        .padding(.leading, -75)
    }
    .frame(width: 800, height: 500)
}
