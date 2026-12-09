//
//  AnalyticsTokenStore.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/8/26.
//

import Foundation

final class AnalyticsTokenStore {
    static let key = "lastSentAnalyticsToken"

    private struct StoredToken: Codable {
        let token: String
        let week: String
    }

    public func getOrCreate(for week: String) -> String {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let stored = try? JSONDecoder().decode(
            StoredToken.self,
            from: data
           ),
           stored.week == week {
            return stored.token
        }

        let stored = StoredToken(
            token: UUID().uuidString.lowercased(),
            week: week
        )

        if let data = try? JSONEncoder().encode(stored) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }

        return stored.token
    }
}
