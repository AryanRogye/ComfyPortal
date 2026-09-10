//
//  TabSection.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/6/26.
//

import SwiftUI

struct TabSection<HeaderContent: View, ContextMenuUI: View>: View {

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

            let isActive = tabManager.activeTab?.id == tab.id || tabManager.splitTab?.id == tab.id

            SidebarTabButton(
                tab: tab.webViewModel,
                tabManager: tabManager,
                faviconService: faviconService,
                isReorderingEnabled: isReorderingEnabled,
                isWiggling: isWiggling,
                isPinned: isPinned,
                isActive: isActive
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

private struct SidebarSectionHeader: View {

    let title: LocalizedStringKey
    let systemImage: String
    let count: Int

    var body: some View {
        HStack(spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.footnote)
                .bold()
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: 8)

            Text(count, format: .number)
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(.quaternary, in: Capsule())
                .accessibilityLabel("\(count) tabs")
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
    }
}
