//
//  HistoryAutoComplete.swift
//  SearchAutoComplete
//
//  Created by Aryan Rogye on 12/14/26.
//

import Foundation

public final class HistoryAutoComplete: AutoCompleteProvider {
    private let maxSuggestions = 8

    public init() {
        super.init(name: .history)
    }

    @MainActor
    public override func resolveWithCompletion(
        _ input: String,
        tabs: [SearchTab],
        searchEngine: String,
        history: HistoryStore,
        completion: @escaping @MainActor ([SearchSuggestion]) -> Void
    ) {
        let query = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let openTabURLs = matchingOpenTabURLs(query, tabs: tabs)

        Task { [maxSuggestions] in
            let records = if query.isEmpty {
                await history.recent(limit: maxSuggestions, excluding: openTabURLs)
            } else {
                await history.matching(query, limit: maxSuggestions, excluding: openTabURLs)
            }
            guard !Task.isCancelled else { return }

            let suggestions = records.enumerated().map { index, record in
                SearchSuggestion(
                    id: "history-\(record.normalizedURL)",
                    title: record.displayTitle,
                    kind: .history,
                    subtitle: record.displayURL,
                    url: record.url,
                    score: AutoCompleteScore.history.rawValue - (index * 100)
                )
            }
            completion(suggestions)
        }
    }

    public override func resolve(
        _ input: String,
        tabs: [SearchTab],
        searchEngine: String,
        history: HistoryStore
    ) -> AsyncStream<[SearchSuggestion]> {
        let query = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let openTabURLs = matchingOpenTabURLs(query, tabs: tabs)

        return AsyncStream { continuation in
            let task = Task { [maxSuggestions] in
                defer { continuation.finish() }
                let records = if query.isEmpty {
                    await history.recent(limit: maxSuggestions, excluding: openTabURLs)
                } else {
                    await history.matching(query, limit: maxSuggestions, excluding: openTabURLs)
                }
                guard !Task.isCancelled else { return }

                let suggestions = records.enumerated().map { index, record in
                    SearchSuggestion(
                        id: "history-\(record.normalizedURL)",
                        title: record.displayTitle,
                        kind: .history,
                        subtitle: record.displayURL,
                        url: record.url,
                        score: AutoCompleteScore.history.rawValue - (index * 100)
                    )
                }
                continuation.yield(suggestions)
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
    /// Suppresses a history row only when a matching open-tab row can represent it.
    private func matchingOpenTabURLs(_ query: String, tabs: [SearchTab]) -> Set<String> {
        Set(TabAutoComplete.matchingTabs(query, tabs: tabs).compactMap {
            $0.url.map(HistoryRecord.normalizedKey(for:))
        })
    }
}
