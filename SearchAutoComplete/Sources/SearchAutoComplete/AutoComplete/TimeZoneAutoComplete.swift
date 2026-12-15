//
//  TimeZoneAutoComplete.swift
//  SearchAutoComplete
//
//  Created by Aryan Rogye on 12/14/26.
//

import Foundation

public final class TimeZoneAutoComplete: AutoCompleteProvider {
    private struct Region: Decodable {
        let name: String
        let timeZoneIdentifiers: [String]
        let subdivisions: [String: Region]?
    }

    private struct TimeZoneRegions: Decodable {
        let countries: [String: Region]
    }

    private static let identifiers = TimeZone.knownTimeZoneIdentifiers

    private static let regions: [String: Region] = {
        guard let url = Bundle.module.url(forResource: "TimeZoneRegions", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let map = try? JSONDecoder().decode(TimeZoneRegions.self, from: data) else { return [:] }
        return map.countries
    }()

    public init() {
        super.init(name: .timeZone)
    }

    @MainActor
    public override func resolveWithCompletion(
        _ input: String,
        tabs: [SearchTab],
        searchEngine: String,
        history: HistoryStore,
        completion: @escaping @MainActor ([SearchSuggestion]) -> Void
    ) {
        let results = suggestions(for: input, at: .now)
        completion(results)
        return
    }

    public override func resolve(
        _ input: String,
        tabs: [SearchTab],
        searchEngine: String,
        history: HistoryStore
    ) -> AsyncStream<[SearchSuggestion]> {
        let results = suggestions(for: input, at: .now)
        return AsyncStream { continuation in
            continuation.yield(results)
            continuation.finish()
        }
    }

    /// Resolves a city like Tokyo or a region like Japan to its local time.
    func suggestions(for input: String, at date: Date) -> [SearchSuggestion] {
        let words = input.split(whereSeparator: \.isWhitespace)
        guard words.count > 2,
              words[0].lowercased() == "time",
              words[1].lowercased() == "in" else { return [] }

        let place = words.dropFirst(2).joined(separator: " ")
        let query = place.replacingOccurrences(of: "_", with: " ")
        let cityMatches = Self.identifiers.filter { identifier in
            let city = identifier.split(separator: "/").last?.replacingOccurrences(of: "_", with: " ")
            return identifier.caseInsensitiveCompare(place) == .orderedSame
                || city?.caseInsensitiveCompare(query) == .orderedSame
        }

        let identifiers: [String]
        if cityMatches.isEmpty {
            let regions = Self.regions.values.flatMap { country in
                [country] + Array((country.subdivisions ?? [:]).values)
            }
            let matches = regions.filter { $0.name.caseInsensitiveCompare(query) == .orderedSame }
            identifiers = Set(matches.flatMap(\.timeZoneIdentifiers)).sorted()
        } else {
            identifiers = cityMatches.sorted()
        }

        let formatter = DateFormatter()
        formatter.timeStyle = .short

        return identifiers.compactMap { identifier -> SearchSuggestion? in
            guard let zone = TimeZone(identifier: identifier) else { return nil }
            formatter.timeZone = zone
            let city = identifier.split(separator: "/").last?.replacingOccurrences(of: "_", with: " ")
            return SearchSuggestion(
                id: "timezone-\(identifier)",
                title: formatter.string(from: date),
                kind: .timeZone,
                subtitle: city ?? identifier,
                score: AutoCompleteScore.timeZone.rawValue
            )
        }
    }
}
