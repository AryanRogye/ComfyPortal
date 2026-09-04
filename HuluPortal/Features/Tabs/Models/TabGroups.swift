//
//  TabGroups.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import Foundation

struct TabGroups: Identifiable {
    let id: UUID
    var name: String = "Unnamed"
    var tabs: [PinnedTab]

    init(id: UUID = UUID(), tabs: [PinnedTab]) {
        self.id = id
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
