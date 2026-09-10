//
//  TabGroup.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import Foundation
import SwiftUI

struct TabGroup: Identifiable {
    let id: UUID
    var name: String
    var isOpen: Bool
    var tabs: [PinnedTab]

    var nonPrivateTabs: [PinnedTab] {
        tabs.filter { !$0.isPrivate }
    }

    init(id: UUID = UUID(), name: String = "Unnamed", isOpen: Bool = true, tabs: [PinnedTab]) {
        self.id = id
        self.name = name
        self.isOpen = isOpen
        self.tabs = tabs
    }

    public func duplicate() -> TabGroup {
        let newTabs = tabs.map { $0.duplicate() }
        return .init(
            name: name,
            isOpen: isOpen,
            tabs: newTabs
        )
    }

    public mutating func toggleIsOpen() {
        self.isOpen.toggle()
    }

    public mutating func changeName(_ name: String) {
        self.name = name
    }

    @discardableResult
    public mutating func remove(_ tab: UUID) -> PinnedTab? {
        guard let index = self.tabs.firstIndex(where: { $0.id == tab }) else { return nil }
        return self.tabs.remove(at: index)
    }

    mutating func add(_ tab: PinnedTab) {
        guard !tabs.contains(where: { $0.id == tab.id }) else {
            return
        }

        tabs.append(tab)
    }
}

/// This filters to only return TabGroups where it contains tabs that are only non private
extension [TabGroup] {
    func onlyPublic() -> [TabGroup] {
        map { group in
            TabGroup(
                id: group.id,
                name: group.name,
                isOpen: group.isOpen,
                tabs: group.tabs.filter { !$0.isPrivate }
            )
        }
    }
}

/// This is for reordering
extension [TabGroup] {
    func index(tabID: UUID) -> Int? {
        firstIndex(where: { $0.tabs.contains(where: { $0.id == tabID})})
    }

    func index(groupID: UUID) -> Int? {
        firstIndex(where: { $0.id == groupID })
    }
}
