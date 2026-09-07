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
    @Binding var showSidebar: Bool
    @Binding var showIntelligence: Bool
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService

    let sidebarWidth: CGFloat = 300
    @State var isReorderingEnabled = false
    /// This is used for the UI to indicate if something is shaking or not
    @State private var isWiggling = false

    @State private var showRenameGroupAlert = false
    @State private var groupName = ""
    @State private var groupRenaming: TabGroup?

    var body: some View {
        ScrollViewReader { proxy in
            VStack {
                ScrollView(.vertical, showsIndicators: false) {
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

                HStack(spacing: 8) {
                    addTabButton(proxy: proxy)

                    reorderTabsButton

                    privateTabButton(proxy: proxy)

                    aiButton

                    settingsButton
                }
                .padding(.horizontal)
            }
        }
        .frame(width: sidebarWidth)
        .frame(maxHeight: .infinity)
        .background(.ultraThinMaterial)
        .alert("Change Group Name", isPresented: $showRenameGroupAlert) {
            TextField("Group Name", text: $groupName)

            Button("Cancel", role: .cancel) {
                groupName = ""
            }

            Button("Rename") {
                if let groupRenaming {
                    tabManager.renameGroup(groupRenaming, to: groupName)
                }
                self.groupRenaming = nil
                groupName = ""
            }
        } message: {
            Text("Enter a new name for the tab group.")
        }
        .onChange(of: isReorderingEnabled) { oldValue, newValue in
            if newValue {
                isWiggling = true
            } else {
                isWiggling = false
            }
        }
    }

    private var tabGroups: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(tabManager.tabGroups) { group in
                VStack(alignment: .leading, spacing: 8) {
                    Button(action: { tabManager.toggleGroupOpening(group) }) {
                        HStack {
                            Text(group.name)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.9)
                                .truncationMode(.tail)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            Spacer()

                            Image(systemName: "chevron.right")
                                .resizable()
                                .frame(width: 8, height: 12)
                                .foregroundStyle(.secondary)
                                .rotationEffect(.degrees(
                                    group.isOpen ? 90 : 0
                                ))
                                .padding(.trailing, 4)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if group.isOpen {
                        if group.tabs.isEmpty && isReorderingEnabled {
                            EmptyTabDropTarget(
                                collectionID: .group(group.id),
                                tabManager: tabManager
                            )
                        }

                        ForEach(group.tabs.map(ReorderableTab.pinned)) { tab in
                            SidebarTabButton(
                                tab: tab.webViewModel,
                                tabManager: tabManager,
                                faviconService: faviconService,
                                isReorderingEnabled: isReorderingEnabled,
                                isWiggling: isWiggling,
                                isPinned: true,
                                isActive: tabManager.activeTab?.id == tab.id,
                                horizontalPadding: 0
                            )
                            .contextMenu {
                                if !isReorderingEnabled {
                                    Button(action: { tabManager.unpinGroupedTab(tab.webViewModel, inGroup: group) }) {
                                        Label("Unpin", systemImage: "pin.slash")
                                    }
                                    if let pinnedTab = tab.pinnedTab {
                                        Button(action: { tabManager.removeFromGroup(group, pinnedTab) }) {
                                            Label("Remove From Group", systemImage: "rectangle.stack.badge.minus")
                                        }
                                    }
                                    NavigationLink {
                                        TabInfoView(tab: tab.webViewModel)
                                    } label: {
                                        Label("Info", systemImage: "info.circle")
                                    }
                                }
                            }
                        }
                        .if(isReorderingEnabled) {
                            $0.reorderable(collectionID: TabCollectionID.group(group.id))
                        }
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity)
                .background {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(.ultraThickMaterial)
                }
                .padding(.horizontal, 10)
                .contextMenu {
                    if !isReorderingEnabled {
                        Button(action: {
                            showRenameGroupAlert = true
                            groupName = group.name
                            self.groupRenaming = group
                        }) {
                            Label("Rename", systemImage: "pencil")
                        }
                        Button("Delete Group", role: .destructive) {
                            tabManager.deleteTabGroup(group)
                        }
                    }
                }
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
                tabGroups
            } contextMenuUI: { tab in
                if !isReorderingEnabled {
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
                faviconService: faviconService
            ) {

            } contextMenuUI: { tab in
                if !isReorderingEnabled {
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
        }
    }

    @ViewBuilder
    private func addTabButton(proxy: ScrollViewProxy) -> some View {
        if !isReorderingEnabled {
            SidebarBottomButton {
                tabManager.addTab()

                if let last = tabManager.tabs.last {
                    withAnimation {
                        proxy.scrollTo(last.id)
                    }
                }

                showSidebar = false
            } label: {
                Image(systemName: "plus")
            }
        }
    }

    private var reorderTabsButton: some View {
        SidebarBottomButton {
            isReorderingEnabled.toggle()
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .rotationEffect(
                    .degrees(!isReorderingEnabled ? 0 : isWiggling ? -5 : 5)
                )
                .modifier(WiggleModifier(
                    isReorderingEnabled: isReorderingEnabled,
                    isWiggling: isWiggling
                ))
        }
    }

    @ViewBuilder
    private func privateTabButton(proxy: ScrollViewProxy) -> some View {
        if !isReorderingEnabled {
            SidebarBottomButton {
                let tab = tabManager.addTab(isPrivate: true)
                withAnimation { proxy.scrollTo(tab.id) }
            } label: {
                Image(systemName: "eye.slash")
                    .accessibilityLabel("New private tab")
            }
        }
    }

    @ViewBuilder
    private var aiButton: some View {
        if !isReorderingEnabled {
            SidebarBottomButton {
                showIntelligence.toggle()
            } label: {
                Image(systemName: "apple.intelligence")
            }
        }
    }

    @ViewBuilder
    private var settingsButton: some View {
        if !isReorderingEnabled {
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
                                .white.opacity(0.2),
                                lineWidth: 1
                            )
                    }
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Tab Section
private struct TabSection<HeaderContent: View, ContextMenuUI: View>: View {

    let sectionHeaderTitle: LocalizedStringKey
    let sectionHeaderSystemImage: String
    let tabs: [ReorderableTab]
    let isPinned: Bool
    let isReorderingEnabled: Bool
    let isWiggling: Bool
    var sectionHeaderCount: Int
    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    @ViewBuilder var headerContent: HeaderContent
    @ViewBuilder var contextMenuUI: (WebViewModel) -> ContextMenuUI


    var body: some View {
        SidebarSectionHeader(
            title: sectionHeaderTitle,
            systemImage: sectionHeaderSystemImage,
            count: sectionHeaderCount
        )

        if !tabs.isEmpty {
            Divider()
        }

        headerContent

        if tabs.isEmpty && isReorderingEnabled {
            EmptyTabDropTarget(
                collectionID: collectionID,
                tabManager: tabManager
            )
        }

        ForEach(tabs, id: \.id) { tab in
            SidebarTabButton(
                tab: tab.webViewModel,
                tabManager: tabManager,
                faviconService: faviconService,
                isReorderingEnabled: isReorderingEnabled,
                isWiggling: isWiggling,
                isPinned: isPinned,
                isActive: tabManager.activeTab?.id == tab.id
            )
            .contextMenu {
                contextMenuUI(tab.webViewModel)
            }
        }
        .if(isReorderingEnabled) {
            $0.reorderable(collectionID: collectionID)
        }
    }

    private var collectionID: TabCollectionID {
        isPinned ? .pinned : .regular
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
                            .white.opacity(0.2),
                            lineWidth: 1
                        )
                }
        }
        .buttonStyle(.plain)
    }
}
