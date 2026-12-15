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
            TabAutoComplete(),
            HistoryAutoComplete(),
            SafariAutoCompelete()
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
    private var callbackRequest = 0

    func waitForCompletion() async {
        await suggestionTask?.value
    }

    public func cancel() {
        callbackRequest += 1
        suggestionTask?.cancel()
        suggestionTask = nil
    }

    public func suggestionsWithCompletionHandler(
        for input: String,
        tabs: [SearchTab],
        searchEngine: String,
        isPrivate: Bool,
        searchSuggestionsUseGoogle: Bool,
        completion: @MainActor @Sendable @escaping ([SearchSuggestion]) -> Void
    ) {
        cancel()
        let request = callbackRequest
        let activeProviders = providers.filter {
            $0.name != .safari || (!isPrivate && searchSuggestionsUseGoogle)
        }
        guard !input.isEmpty, !activeProviders.isEmpty else {
            completion([])
            return
        }

        var pending = activeProviders.count
        var accumulated: [SearchSuggestion] = []
        for provider in activeProviders {
            guard request == callbackRequest else { break }
            provider.resolveWithCompletion(input, tabs: tabs, searchEngine: searchEngine, history: historyStore) { [weak self] batch in
                guard self?.callbackRequest == request else { return }
                pending -= 1
                if batch.isEmpty {
                    if pending == 0 && accumulated.isEmpty { completion([]) }
                    return
                }
                accumulated.append(contentsOf: batch)
                completion(accumulated.sorted {
                    $0.score == $1.score ? $0.id < $1.id : $0.score > $1.score
                })
            }
        }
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
        cancel()
        if input.isEmpty {
            completion([])
            return
        }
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
