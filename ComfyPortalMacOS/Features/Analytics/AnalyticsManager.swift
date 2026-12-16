//
//  AnalyticsManager.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/8/26.
//

import Foundation
import Defaults

@Observable
@MainActor
final class AnalyticsManager {

    var analyticsEnabled: Bool = Defaults[.analyticsEnabled] {
        didSet {
            Defaults[.analyticsEnabled] = analyticsEnabled
            if analyticsEnabled {
                markAnalytics()
            } else {
                analyticsTask?.cancel()
            }
        }
    }

    struct AnalyticsPayload: Encodable {
        let token: String
        let week: String

        /// Encodes sample values using the same fields as a real check-in.
        static var exampleJSON: String? {
            let example = Self(token: "7b58d0c8-2eaf-4c20-93da-785efb1c942d", week: "2026-W50")
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            guard let data = try? encoder.encode(example) else { return nil }
            return String(decoding: data, as: UTF8.self)
        }
    }

    private let dateStore = AnalyticsDateStore()
    private let tokenStore = AnalyticsTokenStore()

    private var error: String?
    private var analyticsTask: Task<Void, Never>?

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    public func markAnalytics() {
        guard analyticsEnabled else { return }
        guard analyticsTask == nil else { return }

        let now = Date.now
        let week = getISOWeek(for: now)

        if let lastAnalytics = dateStore.get() {
            if getISOWeek(for: lastAnalytics) == week {
                return
            }
        }

        let token = tokenStore.getOrCreate(for: week)

        guard let url = URL(string: "https://analytics.aryanrogye.workers.dev/check-in") else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"

        let payload = AnalyticsPayload(token: token, week: week)

        request.setValue(
            "application/json",
            forHTTPHeaderField: "Content-Type"
        )

        analyticsTask = Task {
            defer {
                analyticsTask = nil
            }

            do {
                request.httpBody = try JSONEncoder().encode(payload)

                /// the request makes the send anyways so we wont cancel anything after
                let (_, response) = try await URLSession.shared.data(for: request)

                guard let response = response as? HTTPURLResponse else {
                    return
                }

                guard response.statusCode == 200 else {
                    return
                }

                dateStore.markSent(now)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    private func getISOWeek(for date: Date) -> String {
        let year = calendar.component(.yearForWeekOfYear, from: date)
        let week = calendar.component(.weekOfYear, from: date)

        return String(format: "%04d-W%02d", year, week)
    }
}
