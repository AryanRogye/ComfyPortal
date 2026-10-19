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

    let height: CGFloat
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    @Binding var isSearchFieldFocused: Bool

    /// when we hover over a a tab for > 0.5 seconds we'll show info about the tab
    let onHoverAreaForTab: (HoverTabInfo?) -> Void

    var body: some View {
        HStack {
            addButton
            PinnedTabsTopBarContainer(
                tabManager: tabManager,
                faviconService: faviconService,
                isSearchFieldFocused: $isSearchFieldFocused,
                onHoverAreaForTab: onHoverAreaForTab
            )
            .border(.black)
            RegularTabsTopBarContainer(
                tabManager: tabManager,
                faviconService: faviconService,
                isSearchFieldFocused: $isSearchFieldFocused,
                onHoverAreaForTab: onHoverAreaForTab
            )
            .border(.black)
        }
        .padding(.leading, 90)
        .frame(height: height)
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
