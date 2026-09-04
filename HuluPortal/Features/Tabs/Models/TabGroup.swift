//
//  TabGroup.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import Foundation

struct TabGroup: Identifiable {
    let id: UUID
    var name: String
    var tabs: [PinnedTab]

    var nonPrivateTabs: [PinnedTab] {
        tabs.filter { !$0.isPrivate }
    }

    init(id: UUID = UUID(), name: String = "Unnamed", tabs: [PinnedTab]) {
        self.id = id
        self.name = name
        self.tabs = tabs
    }

    public mutating func changeName(_ name: String) {
        self.name = name
    }

    public mutating func remove(_ tab: UUID) {
        self.tabs.removeAll(where: { $0.id == tab })
    }

    public mutating func add(_ tab: PinnedTab) {
        tabs.append(tab)
    }
}

extension [TabGroup] {
    func onlyPublic() -> [TabGroup] {
        map { group in
            TabGroup(
                id: group.id,
                name: group.name,
                tabs: group.tabs.filter { !$0.isPrivate }
            )
        }
    }
}
