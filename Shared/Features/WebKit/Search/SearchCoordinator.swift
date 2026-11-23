//
//  SearchCoordinator.swift
//  ComfyBrowser
//
//  Created by Aryan Rogye on 5/16/26.
//

import Foundation

/// `SuggestionIndex`
/// stores history in RAM so lookup is fast
///
/// `SearchInputResolver`
/// decides: "is this a URL, domain, search, or empty?"
///
/// `SearchSuggestionProvider`
/// combines everything into rows for the omnibar

@Observable
@MainActor
final class SearchCoordinator {
    
    private(set) var historyStore = HistoryStore()
    let suggestionIndex = SuggestionIndex()
    let suggestionProvider = SearchSuggestionProvider()
    private var didLoadHistory = false
    private var pendingVisits: [(url: URL, title: String?)] = []
    private(set) var history: [HistoryRecord] = []

    init() {
        loadSearchHistory()
    }
}

extension SearchCoordinator {
    public func resolve(
        _ input: String,
        with searchEngine: SearchEngine
    ) -> SearchQueryIntent {
        UserSearchResolver.resolve(
            input,
            searchEngine: searchEngine
        )
    }
    
    public func suggestions(
        for query: String,
        with searchEngine: SearchEngine,
        tabs: [any Tab],
    ) -> [SearchSuggestion] {
        suggestionProvider.suggestions(
            for: query,
            tabs: tabs,
            index: suggestionIndex,
            searchEngine: searchEngine
        )
    }
}

extension SearchCoordinator {
    internal func loadSearchHistory() {
        Task { @MainActor in
            let store = await HistoryStore.make()
            let recent = await store.recent(limit: 2000)
            
            historyStore = store
            history = Array(recent.prefix(15))

            suggestionIndex.warm(with: recent)
            
            didLoadHistory = true
            
            let pending = pendingVisits
            pendingVisits.removeAll()
            
            for visit in pending {
                recordHistoryVisit(
                    url: visit.url,
                    title: visit.title,
                    isPrivate: false
                )
            }
        }
    }
    
    public func recordHistoryVisit(
        url: URL,
        title: String?,
        isPrivate: Bool
    ) {
        guard !isPrivate else { return }

        guard didLoadHistory else {
            pendingVisits.append((url, title))
            return
        }
        
        Task { @MainActor in
            guard let record = await historyStore.recordVisit(
                url: url,
                title: title
            ) else { return }
            
            suggestionIndex.update(with: record)
            history = await historyStore.recent(limit: 15)
        }
    }
}
