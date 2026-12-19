//
//  BrowserProfile.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/19/26.
//

import Foundation
import WebKit

struct BrowserProfile: Codable, Identifiable, Hashable {
    let id: UUID
    let name: String
    let isDefault: Bool

    func websiteDataStore() -> WKWebsiteDataStore {
        if isDefault {
            return .default()
        }
        return WKWebsiteDataStore(forIdentifier: id)
    }
}
