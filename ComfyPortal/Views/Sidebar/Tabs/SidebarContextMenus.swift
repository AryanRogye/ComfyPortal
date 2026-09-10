//
//  SidebarContextMenus.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/9/26.
//

import SwiftUI


enum SidebarContextMenu {

    // MARK: - Tab Group Context Menu
    struct TabGroupContextMenu: View {

        let isReorderingEnabled: Bool
        let group: TabGroup
        let tabManager: TabManager

        @Binding var showRenameGroupAlert: Bool
        @Binding var groupName: String
        @Binding var groupRenaming: TabGroup?

        var body: some View {
            if !isReorderingEnabled {
                Button(action: {
                    showRenameGroupAlert = true
                    groupName = group.name
                    groupRenaming = group
                }) {
                    Label("Rename", systemImage: "pencil")
                }
                Button(action: { tabManager.duplicateTabGroup(group)}) {
                    Label("Duplicate", systemImage: "doc.badge.plus")
                }
                Divider()
                Button("Delete Group", role: .destructive) {
                    tabManager.deleteTabGroup(group)
                }
            }
        }
    }

    // MARK: - Tab Group Tabs Context Menu
    struct TabGroupTabsContextMenu: View {

        let tab: ReorderableTab
        let group: TabGroup
        let isReorderingEnabled: Bool
        let tabManager: TabManager

        var body: some View {
            if !isReorderingEnabled {
                if tabManager.splitTabID == tab.id {
                    UnSplitButton(tab: tab.webViewModel, tabManager: tabManager)
                } else if tabManager.activeTabID != tab.webViewModel.id {
                    SplitButton(tab: tab.webViewModel, tabManager: tabManager)
                }
                ReturnToPinnedTabButton(tab: tab.webViewModel, tabManager: tabManager)
                Divider()
                OpenTabGroupTabInNewWindowButton(tab: tab.webViewModel, group: group, tabManager: tabManager)
                DuplicateTabGroupTabButton(tab: tab.webViewModel, group: group, tabManager: tabManager)
                UnpinGroupedTabButton(tab: tab.webViewModel, group: group, tabManager: tabManager)
                if let pinnedTab = tab.pinnedTab {
                    Divider()
                    MoveGroupedTabButton(tab: pinnedTab, group: group, tabManager: tabManager)
                    RemoveTabGroupButton(tab: pinnedTab, group: group, tabManager: tabManager)
                }
                Divider()
                InfoButton(tab: tab.webViewModel)
            }
        }
    }

    // MARK: - Pinned ContextMenu
    struct PinnedContextMenu: View {
        let tab: WebViewModel
        let isReorderingEnabled: Bool
        let tabManager: TabManager

        var body: some View {
            if !isReorderingEnabled {
                if tabManager.splitTabID == tab.id {
                    UnSplitButton(tab: tab, tabManager: tabManager)
                } else if tabManager.activeTabID != tab.id {
                    SplitButton(tab: tab, tabManager: tabManager)
                }
                ReturnToPinnedTabButton(tab: tab, tabManager: tabManager)
                Divider()
                OpenInNewWindowButton(tab: tab, tabManager: tabManager)
                DuplicateButton(tab: tab, tabManager: tabManager)
                UnPinTabButton(tab: tab, tabManager: tabManager)
                Divider()
                MoveToTabGroup(tab: tab, tabManager: tabManager)
                CreateTabGroupButton(tab: tab, tabManager: tabManager)
                Divider()
                InfoButton(tab: tab)
            }
        }
    }

    // MARK: - Regular Context Menu
    struct RegularContextMenu: View {
        let tab: WebViewModel
        let isReorderingEnabled: Bool
        let tabManager: TabManager

        var body: some View {
            if !isReorderingEnabled {
                if tabManager.splitTabID == tab.id || tabManager.activeTabID != tab.id {
                    if tabManager.splitTabID == tab.id {
                        UnSplitButton(tab: tab, tabManager: tabManager)
                    } else if tabManager.activeTabID != tab.id {
                        SplitButton(tab: tab, tabManager: tabManager)
                    }
                    Divider()
                }
                OpenInNewWindowButton(tab: tab, tabManager: tabManager)
                DuplicateButton(tab: tab, tabManager: tabManager)
                if !tab.isPrivate {
                    PinTabButton(tab: tab, tabManager: tabManager)
                    Divider()
                    MoveToTabGroup(tab: tab, tabManager: tabManager)
                    CreateTabGroupButton(tab: tab, tabManager: tabManager)
                }
                Divider()
                InfoButton(tab: tab)
            }
        }
    }

    // MARK: - Split Button
    private struct SplitButton: View {

        let tab: WebViewModel
        let tabManager: TabManager

        var body: some View {
            Button(action: { tabManager.enterSplit(with: tab) }) {
                Label("Split", systemImage: "rectangle.split.2x1")
            }
        }
    }

    // MARK: - UnSplit Button
    private struct UnSplitButton: View {

        let tab: WebViewModel
        let tabManager: TabManager

        var body: some View {
            Button(action: { tabManager.exitSplit() }) {
                Label("UnSplit", systemImage: "rectangle.split.2x1.slash")
            }
        }
    }

    // MARK: - Create Tab Group Button
    private struct CreateTabGroupButton: View {

        let tab: WebViewModel
        let tabManager: TabManager

        var body: some View {
            Button(action: { tabManager.createTabGroup(tab) }) {
                Label("Create Tab Group", systemImage: "rectangle.stack")
            }
        }
    }

    // MARK: - Remove Tab Group Button
    struct RemoveTabGroupButton: View {

        let tab: PinnedTab
        let group: TabGroup
        let tabManager: TabManager

        var body: some View {
            Button(role: .destructive, action: { tabManager.removeFromGroup(group, tab) }) {
                Label("Remove From Group", systemImage: "rectangle.stack.badge.minus")
            }
        }
    }

    // MARK: - Info Button
    struct InfoButton: View {

        let tab: WebViewModel

        var body: some View {
            NavigationLink {
                TabInfoView(tab: tab)
            } label: {
                Label("Info", systemImage: "info.circle")
            }
        }
    }

    // MARK: - Pin Tab Button
    struct PinTabButton: View {

        let tab: WebViewModel
        let tabManager: TabManager

        var body: some View {
            Button(action: { tabManager.pinTab(tab) }) {
                Label("Pin", systemImage: "pin")
            }
        }
    }

    // MARK: - UnPin Tab Button
    struct UnPinTabButton: View {

        let tab: WebViewModel
        let tabManager: TabManager

        var body: some View {
            Button(action: { tabManager.unpinTab(tab) }) {
                Label("Unpin", systemImage: "pin.slash")
            }
        }
    }

    // MARK: - UnPin Grouped Tab Button
    struct UnpinGroupedTabButton: View {

        let tab: WebViewModel
        let group: TabGroup
        let tabManager: TabManager

        var body: some View {
            Button(action: { tabManager.unpinGroupedTab(tab, inGroup: group) }) {
                Label("Unpin", systemImage: "pin.slash")
            }
        }
    }

    // MARK: - Duplicate Tab Button
    struct DuplicateButton: View {

        let tab: WebViewModel
        let tabManager: TabManager

        var body: some View {
            Button(action: { tabManager.duplicateTab(tab) }) {
                Label("Duplicate", systemImage: "doc.badge.plus")
            }
        }
    }

    // MARK: - Duplicate TabGroup Button
    struct DuplicateTabGroupTabButton: View {

        let tab: WebViewModel
        let group: TabGroup
        let tabManager: TabManager

        var body: some View {
            Button {
                tabManager.duplicateTab(tab, inGroup: group)
            } label: {
                Label("Duplicate", systemImage: "doc.badge.plus")
            }
        }
    }

    // MARK: - Return To Pinned Tab Button
    struct ReturnToPinnedTabButton: View {

        let tab: WebViewModel
        let tabManager: TabManager

        var body: some View {
            Button {
                tabManager.returnToPinnedPage(tab)
            } label: {
                Label("Back to Pinned", systemImage: "arrow.uturn.backward")
            }
        }
    }

    // MARK: - Open In New Window Button
    struct OpenInNewWindowButton: View {
        let tab: WebViewModel
        let tabManager: TabManager

        var body: some View {
            Button {
                tabManager.openInNewWindow(tab)
            } label: {
                Label("Open in New Window", systemImage: "macwindow.badge.plus")
            }
        }
    }

    // MARK: - Open TabGroup Tab In New Window Button
    struct OpenTabGroupTabInNewWindowButton: View {
        let tab: WebViewModel
        let group: TabGroup
        let tabManager: TabManager

        var body: some View {
            Button {
                tabManager.openInNewWindow(tab, inGroup: group)
            } label: {
                Label("Open Separately", systemImage: "macwindow.badge.plus")
            }
        }
    }

    // MARK: - Move To TabGroup
    struct MoveToTabGroup: View {

        let tab: WebViewModel
        let tabManager: TabManager

        var body: some View {
            Menu {
                ForEach(tabManager.tabGroups, id: \.id) { group in
                    Button {
                        tabManager.move(tab, intoGroup: group)
                    } label: {
                        Text(group.name)
                    }
                }
            } label: {
                Label("Move Tab to Group", systemImage: "folder")
            }
        }
    }

    // MARK: - Move Grouped Tab To TabGroup
    struct MoveGroupedTabButton: View {

        let tab: PinnedTab
        let group: TabGroup
        let tabManager: TabManager

        var body: some View {
            Menu {
                ForEach(tabManager.tabGroups, id: \.id) { tabGroup in
                    Button {
                        tabManager.move(tab, fromGroup: group, intoGroup: tabGroup)
                    } label: {
                        LabeledContent(tabGroup.name) {
                            if group.id == tabGroup.id {
                                Image(systemName: "checkmark.circle.fill")
                            }
                        }
                    }
                }
            } label: {
                Label("Move Tab to Group", systemImage: "folder")
            }
        }
    }
}
