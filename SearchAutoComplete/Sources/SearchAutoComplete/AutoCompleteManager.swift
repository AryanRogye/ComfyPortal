// The Swift Programming Language
// https://docs.swift.org/swift-book

@MainActor
public final class AutoCompleteManager {

    private var providers: [AutoCompleteProvider] = []
    private let historyStore: HistoryStore

    public convenience init(
        folderName: String,
        providers: [AutoCompleteProvider] = [
            CalculatorAutoComplete(),
            TimeZoneAutoComplete(),
            SafariAutoCompelete(),
            TabAutoComplete(),
            HistoryAutoComplete()
        ]
    ) {
        self.init(historyStore: HistoryStore(folderName: folderName), providers: providers)
    }

    public init(
        historyStore: HistoryStore,
        providers: [AutoCompleteProvider] = [
            CalculatorAutoComplete(),
            TimeZoneAutoComplete(),
            SafariAutoCompelete(),
            TabAutoComplete(),
            HistoryAutoComplete()
        ]
    ) {
        self.historyStore = historyStore
        self.providers = providers
    }

    private var suggestionTask: Task<Void, Never>?

    func waitForCompletion() async {
        await suggestionTask?.value
    }

    public func cancel() {
        suggestionTask?.cancel()
        suggestionTask = nil
    }

    public func suggestions(
        for input: String,
        tabs: [SearchTab],
        isPrivate: Bool,
        searchSuggestionsUseGoogle: Bool,
        searchEngine: String
    ) async -> [SearchSuggestion] {
        let streams = providers.compactMap { provider -> AsyncStream<[SearchSuggestion]>? in
            if isPrivate || !searchSuggestionsUseGoogle {
                if provider.name == .safari {
                    return nil
                }
            }
            return provider.resolve(input, tabs: tabs, searchEngine: searchEngine, history: historyStore)
        }
        return await withTaskGroup(of: [SearchSuggestion].self) { group in
            for stream in streams {
                group.addTask {
                    var results: [SearchSuggestion] = []

                    for await suggestions in stream {
                        results.append(contentsOf: suggestions)
                    }

                    return results
                }
            }

            var results: [SearchSuggestion] = []

            for await suggestions in group {
                results.append(contentsOf: suggestions)
            }

            return results
        }
    }

    /// Publishes one complete snapshot so provider batches cannot clear the popup.
    public func suggestions(
        for input: String,
        tabs: [SearchTab],
        searchEngine: String,
        isPrivate: Bool,
        searchSuggestionsUseGoogle: Bool,
        completion: @MainActor @Sendable @escaping ([SearchSuggestion]) -> Void
    ) {
        if input.isEmpty {
            suggestionTask?.cancel()
            completion([])
            return
        }
        suggestionTask?.cancel()
        suggestionTask = Task { [weak self] in
            guard !Task.isCancelled, let self else { return }
            let results = await suggestions(
                for: input,
                tabs: tabs,
                isPrivate: isPrivate,
                searchSuggestionsUseGoogle: searchSuggestionsUseGoogle,
                searchEngine: searchEngine
            )
            guard !Task.isCancelled else { return }
            completion(results.sorted { lhs, rhs in
                if lhs.score == rhs.score {
                    return lhs.id < rhs.id
                }
                return lhs.score > rhs.score
            })
        }
    }
}

//Provider              What it would do
//kOpenTab              Search currently open tabs
//kBookmark             Search saved favorites
//kRecentlyClosedTabs   Find and reopen closed tabs
//kMostVisitedSites     Suggest frequently visited websites
//kHistoryQuick         Quickly match history titles and URLs
//kHistoryUrl           Complete partially typed URLs
//kSearch               Fetch search engine suggestions
//kCalculator           Evaluate mathematical expressions
//kVerbatimMatch        Navigate or search exactly what was typed
//kShortcuts            Learn from previously selected suggestions

//AutocompleteProvider::Type::kKeyword
//AutocompleteProvider::Type::kOpenTab
//AutocompleteProvider::Type::kFeaturedSearch
//AutocompleteProvider::Type::kMostVisitedSites
//AutocompleteProvider::Type::kNone)
//AutocompleteProvider::Type::kRecentlyClosedTabs
//AutocompleteProvider::Type::kNone
//AutocompleteProvider::Type::kContextualSearch
//AutocompleteProvider::Type::kClipboard
//AutocompleteProvider::Type::kMostVisitedSites
//AutocompleteProvider::Type::kVoiceSuggest
//AutocompleteProvider::Type::kContextualSearch
//AutocompleteProvider::Type::kOpenTab
//AutocompleteProvider::Type::kTabGroup
//AutocompleteProvider::Type::kHistoryClusterProvider
//AutocompleteProvider::Type::kZeroSuggest
//AutocompleteProvider::Type::kZeroSuggestLocalHistory
//AutocompleteProvider::Type::kDocument
//AutocompleteProvider::Type::kOnDeviceHead
//AutocompleteProvider::Type::kBuiltin
//AutocompleteProvider::Type::kHistoryQuick
//AutocompleteProvider::Type::kHistoryUrl
//AutocompleteProvider::Type::kSearch
//AutocompleteProvider::Type::kShortcuts
//AutocompleteProvider::Type::kHistoryFuzzy
//AutocompleteProvider::Type::kCalculator
//AutocompleteProvider::Type::kVerbatimMatch
