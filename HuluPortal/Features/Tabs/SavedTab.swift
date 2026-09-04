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
