//
//  PinnedTabGroupMenus.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/2/26.
//

import AppKit

/// An `NSMenuItem` that runs a closure, so menus can be built from
/// `TabManager` state without a `@objc` selector per action.
final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(runHandler), keyEquivalent: "")
        self.target = self
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func runHandler() { handler() }
}

@MainActor
enum PinnedTabGroupMenus {

    /// Group items for a pinned tab's context menu, wherever the tab lives:
    ///
    /// ```
    /// Add to New Group
    /// Move to Group  >  AI, Work   (every group but the tab's own)
    /// Remove from Group            (only for a tab in a group)
    /// ```
    static func makeItemsForPinnedTab(_ tab: any Tab, tabManager: TabManager) -> [NSMenuItem] {
        let location = tabManager.location(ofTabWithID: tab.id)
        var items: [NSMenuItem] = []

        items.append(ClosureMenuItem(title: "Add to New Group") { [weak tabManager] in
            guard let tabManager, let groupID = tabManager.createPinnedTabGroup(containing: tab) else { return }
            promptRename(groupWithID: groupID, tabManager: tabManager)
        })

        let otherGroups = tabManager.pinnedTabGroups.filter { location != .pinnedGroup($0.id) }
        if !otherGroups.isEmpty {
            let moveItem = NSMenuItem(title: "Move to Group", action: nil, keyEquivalent: "")
            let submenu = NSMenu()
            for group in otherGroups {
                submenu.addItem(ClosureMenuItem(title: group.name) { [weak tabManager] in
                    tabManager?.moveTab(withID: tab.id, to: .pinnedGroup(group.id))
                })
            }
            moveItem.submenu = submenu
            items.append(moveItem)
        }

        if case .pinnedGroup = location {
            items.append(ClosureMenuItem(title: "Remove from Group") { [weak tabManager] in
                tabManager?.moveTab(withID: tab.id, to: .pinned)
            })
        }

        return items
    }

    /// Context menu for a group's chip
    static func makeMenuForGroup(withID groupID: UUID, tabManager: TabManager) -> NSMenu? {
        guard let group = tabManager.pinnedTabGroups.first(where: { $0.id == groupID }) else { return nil }
        let menu = NSMenu()

        menu.addItem(ClosureMenuItem(title: group.isExpanded ? "Collapse" : "Expand") { [weak tabManager] in
            tabManager?.togglePinnedTabGroupExpansion(withID: groupID)
        })
        menu.addItem(ClosureMenuItem(title: "Rename...") { [weak tabManager] in
            guard let tabManager else { return }
            promptRename(groupWithID: groupID, tabManager: tabManager)
        })

        let colorItem = NSMenuItem(title: "Color", action: nil, keyEquivalent: "")
        let colorMenu = NSMenu()
        for color in PinnedTabGroupColor.allCases {
            let item = ClosureMenuItem(title: color.displayName) { [weak tabManager] in
                tabManager?.setColor(color, forPinnedTabGroupWithID: groupID)
            }
            item.state = color == group.color ? .on : .off
            colorMenu.addItem(item)
        }
        colorItem.submenu = colorMenu
        menu.addItem(colorItem)

        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "Ungroup") { [weak tabManager] in
            tabManager?.ungroupPinnedTabGroup(withID: groupID)
        })
        menu.addItem(ClosureMenuItem(title: "Delete Group and Tabs") { [weak tabManager] in
            tabManager?.deletePinnedTabGroup(withID: groupID)
        })

        return menu
    }

    /// Asks for a new name in a sheet on the key window
    static func promptRename(groupWithID groupID: UUID, tabManager: TabManager) {
        guard let group = tabManager.pinnedTabGroups.first(where: { $0.id == groupID }),
              let window = NSApp.keyWindow ?? NSApp.mainWindow else { return }

        let alert = AlertMaker.makeAlert(
            messageText: "Rename Group",
            informativeText: "",
            style: .informational,
            buttons: ["Rename", "Cancel"]
        )
        let field = NSTextField(string: group.name)
        field.frame = NSRect(x: 0, y: 0, width: 240, height: 24)
        alert.accessoryView = field
        alert.window.initialFirstResponder = field

        alert.beginSheetModal(for: window) { [weak tabManager] response in
            guard response == .alertFirstButtonReturn else { return }
            tabManager?.renamePinnedTabGroup(withID: groupID, to: field.stringValue)
        }
    }
}
