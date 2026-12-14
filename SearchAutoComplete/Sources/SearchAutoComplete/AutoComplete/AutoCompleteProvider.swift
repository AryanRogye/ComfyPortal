//
//  AutoCompleteProvider.swift
//  SearchAutoComplete
//
//  Created by Aryan Rogye on 12/14/26.
//

public class AutoCompleteProvider {

    public init() {}

    public func resolve(
        _ input: String,
        tabs: [SearchTab],
        searchEngine: String,
        history: HistoryStore,
    ) -> AsyncStream<[SearchSuggestion]> {
        print("Not implemented")
        return AsyncStream { continuation in
            continuation.yield([])
            continuation.finish()
        }
    }
}
