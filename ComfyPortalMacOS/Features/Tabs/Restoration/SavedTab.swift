//
//  SavedTab.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import Foundation

struct SavedTab: Codable, Identifiable, Hashable {
    let id: UUID
    let url: URL?
    let title: String
}
struct SavedPinnedTab: Codable, Identifiable, Hashable {
    let id: UUID
    let intialUrl: URL
    let title: String
}
struct SavedTabGroups: Codable, Identifiable, Hashable {
    let id: UUID
    let name: String
    let isOpen: Bool
    let color: PinnedTabGroupColor
    let tabs: [SavedPinnedTab]

    init(id: UUID, name: String, isOpen: Bool, color: PinnedTabGroupColor, tabs: [SavedPinnedTab]) {
        self.id = id
        self.name = name
        self.isOpen = isOpen
        self.color = color
        self.tabs = tabs
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.tabs = try container.decode([SavedPinnedTab].self, forKey: .tabs)

        /// Newly added things
        self.isOpen = try container.decodeIfPresent(Bool.self, forKey: .isOpen) ?? true
        self.color = try container.decodeIfPresent(PinnedTabGroupColor.self, forKey: .color) ?? .gray
    }
}
