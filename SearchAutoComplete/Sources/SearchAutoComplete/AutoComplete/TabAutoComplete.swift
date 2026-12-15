//
//  TabAutoComplete.swift
//  SearchAutoComplete
//
//  Created by Aryan Rogye on 12/14/26.
//

import Foundation

public final class TabAutoComplete: AutoCompleteProvider {

    public init() {
        super.init(name: .tab)
    }

    public override func resolve(
        _ input: String,
        tabs: [SearchTab],
        searchEngine: String,
        history: HistoryStore,
    ) -> AsyncStream<[SearchSuggestion]> {
        let results = tabs.compactMap { tab -> SearchSuggestion? in
            guard let title = tab.title ?? tab.urlHost ?? tab.url?.absoluteString else {
                return nil
            }
            guard let subtitle = tab.url?.absoluteString else {
                return nil
            }

            let score = scoreMatch(
                query: input,
                title: title,
                subtitle: subtitle,
                baseScore: AutoCompleteScore.tab.rawValue
            )

            guard input.isEmpty || score > AutoCompleteScore.tab.rawValue else {
                return nil
            }

            return SearchSuggestion(
                id: "open-tab-\(tab.id.uuidString)",
                title: title,
                kind: .openTab,
                subtitle: subtitle,
                url: tab.url,
                score: score
            )
        }

        return AsyncStream { continuation in
            continuation.yield(results)
            continuation.finish()
        }
    }

    /// Scores one source match against the query.
    ///
    /// Exact matches beat prefixes, and prefixes beat substring matches.
    private func scoreMatch(
        query: String,
        title: String,
        subtitle: String,
        baseScore: Int
    ) -> Int {
        let normalizedQuery = query.lowercased()
        guard !normalizedQuery.isEmpty else { return baseScore }

        let normalizedTitle = title
        let normalizedSubtitle = subtitle

        if normalizedTitle.compare(normalizedQuery, options: .caseInsensitive) == .orderedSame
            || normalizedSubtitle.compare(normalizedQuery, options: .caseInsensitive) == .orderedSame {
            return baseScore + 100
        }

        if normalizedTitle.range(of: normalizedQuery, options: [.caseInsensitive, .anchored]) != nil
            || normalizedSubtitle.range(of: normalizedQuery, options: [.caseInsensitive, .anchored]) != nil {
            return baseScore + 75
        }

        if normalizedTitle.localizedCaseInsensitiveContains(normalizedQuery)
            || normalizedSubtitle.localizedCaseInsensitiveContains(normalizedQuery) {
            return baseScore + 50
        }

        return baseScore
    }
}
