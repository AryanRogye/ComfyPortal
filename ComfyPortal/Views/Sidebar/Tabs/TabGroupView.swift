//
//  TabGroupView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/6/26.
//

import SwiftUI

struct TabGroupView: View {

    @Bindable var tabManager: TabManager
    @Bindable var faviconService: FaviconService
    @Binding var showRenameGroupAlert: Bool
    @Binding var groupName: String
    @Binding var groupRenaming: TabGroup?
    let isReorderingEnabled: Bool
    let isWiggling: Bool

    var body: some View {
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

                            let isActive = tabManager.activeTab?.id == tab.id || tabManager.splitTab?.id == tab.id

                            SidebarTabButton(
                                tab: tab.webViewModel,
                                tabManager: tabManager,
                                faviconService: faviconService,
                                isReorderingEnabled: isReorderingEnabled,
                                isWiggling: isWiggling,
                                isPinned: true,
                                isActive: isActive,
                                horizontalPadding: 0
                            )
                            .contextMenu {
                                SidebarContextMenu.TabGroupTabsContextMenu(
                                    tab: tab,
                                    group: group,
                                    isReorderingEnabled: isReorderingEnabled,
                                    tabManager: tabManager
                                )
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
                    SidebarContextMenu.TabGroupContextMenu(
                        isReorderingEnabled: isReorderingEnabled,
                        group: group,
                        tabManager: tabManager,
                        showRenameGroupAlert: $showRenameGroupAlert,
                        groupName: $groupName,
                        groupRenaming: $groupRenaming
                    )
                }
            }
        }

    }
}
