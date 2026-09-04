//
//  SidebarView.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import SwiftUI
import WebKit

struct SidebarView: View {

    @Environment(PasskeyService.self) var passkeyService
    @Binding var showIntelligence: Bool
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService

    let sidebarWidth: CGFloat = 250

    var body: some View {
        ScrollViewReader { proxy in
            VStack {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        pinnedSection

                        Divider()
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)

                        regularTabs
                    }
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    .reorderContainer(for: SavedTab.self, move: tabManager.reorderTabs)
                }

                HStack {
                    addTabButton(proxy: proxy)

                    privateTabButton(proxy: proxy)

                    aiButton

                    settingsButton
                }
                .padding(.horizontal)
            }
        }
        .frame(width: sidebarWidth) // Only expand vertically now
        .frame(maxHeight: .infinity)
        .background(.ultraThinMaterial)
    }

    private var pinnedSection: some View {
        TabSection(
            sectionHeaderTitle: "Pinned",
            sectionHeaderSystemImage: "pin.fill",
            tabs: tabManager.pinnedTabs,
            isPinned: true,
            tabManager: tabManager,
            faviconService: faviconService
        ) {
            if tabManager.pinnedTabs.isEmpty {
                Text("Pin a tab to keep it within easy reach.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 4)
            }
        } contextMenuUI: { tab in
            Button(action: { tabManager.unpinTab(tab) }) {
                Label("Unpin", systemImage: "pin.slash")
            }
            NavigationLink {
                TabInfoView(tab: tab)
            } label: {
                Label("Info", systemImage: "info.circle")
            }
        }
    }

    private var regularTabs: some View {
        TabSection(
            sectionHeaderTitle: "Tabs",
            sectionHeaderSystemImage: "rectangle.stack",
            tabs: tabManager.tabs,
            isPinned: false,
            tabManager: tabManager,
            faviconService: faviconService
        ) {

        } contextMenuUI: { tab in
            Button(action: { tabManager.pinTab(tab) }) {
                Label("Pin", systemImage: "pin")
            }
            NavigationLink {
                TabInfoView(tab: tab)
            } label: {
                Label("Info", systemImage: "info.circle")
            }
        }
    }

    private func addTabButton(proxy: ScrollViewProxy) -> some View {
        SidebarBottomButton {
            tabManager.addTab()

            if let last = tabManager.tabs.last {
                withAnimation {
                    proxy.scrollTo(last.id)
                }
            }
        } label: {
            Image(systemName: "plus")
        }
    }

    private func privateTabButton(proxy: ScrollViewProxy) -> some View {
        SidebarBottomButton {
            let tab = tabManager.addTab(isPrivate: true)
            withAnimation { proxy.scrollTo(tab.id) }
        } label: {
            Image(systemName: "eye.slash")
                .accessibilityLabel("New private tab")
        }
    }

    private var aiButton: some View {
        SidebarBottomButton {
            showIntelligence.toggle()
        } label: {
            Image(systemName: "apple.intelligence")
        }
    }

    private var settingsButton: some View {
        NavigationLink {
            SettingsView(tabManager: tabManager)
                .environment(passkeyService)
        } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white.opacity(0.7))
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(
                    .white.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 8)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(
                            Color.green.opacity(0.5),
                            lineWidth: 1
                        )
                }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Tab Section
private struct TabSection<TabItem: Tab, HeaderContent: View, ContextMenuUI: View>: View {

    let sectionHeaderTitle: LocalizedStringKey
    let sectionHeaderSystemImage: String
    let tabs: [TabItem]
    let isPinned: Bool
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    @ViewBuilder var headerContent: HeaderContent
    @ViewBuilder var contextMenuUI: (WebViewModel) -> ContextMenuUI

    var sectionHeaderCount: Int {
        tabs.count
    }

    var body: some View {
        SidebarSectionHeader(
            title: sectionHeaderTitle,
            systemImage: sectionHeaderSystemImage,
            count: sectionHeaderCount
        )

        headerContent

        ForEach(tabs, id: \.id) { tab in
            SidebarTabButton(
                tab: tab.webViewModel,
                tabManager: tabManager,
                faviconService: faviconService,
                isPinned: isPinned,
                isActive: tabManager.activeTab?.id == tab.id
            )
            .contextMenu {
                contextMenuUI(tab.webViewModel)
            }
        }
        .if(isPinned) {
            $0.reorderable()
        }
    }
}

// MARK: - Sidebar Bottom Button
private struct SidebarBottomButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Button(action: action) {
            label
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white.opacity(0.7))
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(
                    .white.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 8)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(
                            Color.green.opacity(0.5),
                            lineWidth: 1
                        )
                }
        }
        .buttonStyle(.plain)
    }
}
