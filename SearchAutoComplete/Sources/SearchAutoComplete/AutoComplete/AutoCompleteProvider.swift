//
//  AutoCompleteProvider.swift
//  SearchAutoComplete
//
//  Created by Aryan Rogye on 12/14/26.
//

public enum AutoCompleteProviderName: String {
    case calculator = "Calculator"
    case timeZone = "TimeZone"
    case history = "History"
    case tab = "Tab"
    case safari = "Safari"
}

public class AutoCompleteProvider {

    let name: AutoCompleteProviderName

    public init(name: AutoCompleteProviderName) {
        self.name = name
    }

    @MainActor
    public func resolveWithCompletion(
        _ input: String,
        tabs: [SearchTab],
        searchEngine: String,
        history: HistoryStore,
        completion: @escaping @MainActor ([SearchSuggestion]) -> Void
    ) {
        print("Not implemented")
        completion([])
        return
    }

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
