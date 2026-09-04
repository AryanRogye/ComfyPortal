//
//  SavedTab.swift
//  HuluPortal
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
    let tabs: [SavedPinnedTab]
}
