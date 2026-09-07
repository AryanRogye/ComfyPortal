//
//  SidebarTabs.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/6/26.
//

import SwiftUI

struct SidebarTabs: View {

    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    @Binding var showRenameGroupAlert: Bool
    @Binding var groupName: String
    @Binding var groupRenaming: TabGroup?
    let isReorderingEnabled: Bool
    let isWiggling: Bool

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 24) {
            pinnedSection

            regularTabs
        }
        .padding(.top, 12)
        .padding(.bottom, 8)
        .if(isReorderingEnabled) {
            $0.reorderContainer(
                for: ReorderableTab.self,
                in: TabCollectionID.self,
                move: tabManager.reorderTabs
            )
            .dragContainer(for: ReorderableTab.self) { (draggedIDs: [ReorderableTab.ID]) -> [ReorderableTab] in
                tabManager.reorderableTabs(ids: draggedIDs)
            }
        }
    }

    private var pinnedSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            TabSection(
                sectionHeaderTitle: "Pinned",
                sectionHeaderSystemImage: "pin.fill",
                tabs: tabManager.pinnedTabs.map(ReorderableTab.pinned),
                isPinned: true,
                isReorderingEnabled: isReorderingEnabled,
                isWiggling: isWiggling,
                sectionHeaderCount: tabManager.pinnedTabs.count + tabManager.groupedTabs.count,
                tabManager: tabManager,
                faviconService: faviconService
            ) {
                if tabManager.pinnedTabs.isEmpty
                    && tabManager.groupedTabs.isEmpty
                    && !isReorderingEnabled {
                    Text("Pin a tab to keep it within easy reach.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 4)
                }
                TabGroupView(
                    tabManager: tabManager,
                    faviconService: faviconService,
                    showRenameGroupAlert: $showRenameGroupAlert,
                    groupName: $groupName,
                    groupRenaming: $groupRenaming,
                    isReorderingEnabled: isReorderingEnabled,
                    isWiggling: isWiggling
                )
            } contextMenuUI: { tab in
                if !isReorderingEnabled {
                    if tabManager.splitTabID == tab.id {
                        Button(action: { tabManager.exitSplit() }) {
                            Label("UnSplit", systemImage: "rectangle.split.2x1.slash")
                        }
                    } else if tabManager.activeTabID != tab.id {
                        Button(action: { tabManager.enterSplit(with: tab) }) {
                            Label("Split", systemImage: "rectangle.split.2x1")
                        }
                    }
                    Button(action: { tabManager.unpinTab(tab) }) {
                        Label("Unpin", systemImage: "pin.slash")
                    }
                    Button(action: { tabManager.createTabGroup(tab) }) {
                        Label("Create Tab Group", systemImage: "rectangle.stack")
                    }
                    NavigationLink {
                        TabInfoView(tab: tab)
                    } label: {
                        Label("Info", systemImage: "info.circle")
                    }
                }
            }
        }
    }

    private var regularTabs: some View {
        VStack(alignment: .leading, spacing: 8) {
            TabSection(
                sectionHeaderTitle: "Tabs",
                sectionHeaderSystemImage: "rectangle.stack",
                tabs: tabManager.tabs.map(ReorderableTab.regular),
                isPinned: false,
                isReorderingEnabled: isReorderingEnabled,
                isWiggling: isWiggling,
                sectionHeaderCount: tabManager.tabs.count,
                tabManager: tabManager,
                faviconService: faviconService,
                headerContent: { },
                contextMenuUI: { tab in
                    if !isReorderingEnabled {
                        if tabManager.splitTabID == tab.id {
                            Button(action: { tabManager.exitSplit() }) {
                                Label("UnSplit", systemImage: "rectangle.split.2x1.slash")
                            }
                        } else if tabManager.activeTabID != tab.id {
                            Button(action: { tabManager.enterSplit(with: tab) }) {
                                Label("Split", systemImage: "rectangle.split.2x1")
                            }
                        }
                        if !tab.isPrivate {
                            Button(action: { tabManager.pinTab(tab) }) {
                                Label("Pin", systemImage: "pin")
                            }
                            Button(action: { tabManager.createTabGroup(tab) }) {
                                Label("Create Tab Group", systemImage: "rectangle.stack")
                            }
                        }
                        NavigationLink {
                            TabInfoView(tab: tab)
                        } label: {
                            Label("Info", systemImage: "info.circle")
                        }
                    }
                }
            )
        }
    }
}
