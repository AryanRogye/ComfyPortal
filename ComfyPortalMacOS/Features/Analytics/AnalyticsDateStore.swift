//
//  AnalyticsDateStore.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/8/26.
//

import Foundation

final class AnalyticsDateStore {

    private static let key = "lastSentAnalytics"

    public func get() -> Date? {
        UserDefaults.standard.object(forKey: Self.key) as? Date
    }

    public func markSent(_ date: Date) {
        UserDefaults.standard.set(date, forKey: Self.key)
    }
}
