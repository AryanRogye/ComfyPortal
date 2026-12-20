//
//  SearchCoordinator.swift
//  ComfyBrowser
//
//  Created by Aryan Rogye on 5/16/26.
//

import Foundation
import SearchAutoComplete
import Defaults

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
    
    private(set) var historyStore: HistoryStore
    let autoCompleteManager: AutoCompleteManager
    private var didLoadHistory = false
    private var pendingVisits: [(url: URL, title: String?)] = []
    private(set) var history: [HistoryRecord] = []

    var searchSuggestionsUseGoogle: Bool = Defaults[.searchSuggestionsUseGoogle] {
        didSet {
            Defaults[.searchSuggestionsUseGoogle] = searchSuggestionsUseGoogle
        }
    }

    init(profileName: String? = nil) {
        let fileURL = profileName.map { name in
            let fileName = name.replacingOccurrences(of: "%", with: "%25")
                .replacingOccurrences(of: "/", with: "%2F")

            return URL.applicationSupportDirectory
                .appending(path: "ComfyPortal", directoryHint: .isDirectory)
                .appending(path: "\(fileName).SearchHistory.json", directoryHint: .notDirectory)
        }
        let historyStore = HistoryStore(fileURL: fileURL, folderName: "ComfyPortal")
        #if os(iOS)
        // Keep iOS autocomplete local, as it was before the package migration.
        self.autoCompleteManager = .init(
            historyStore: historyStore,
            providers: [CalculatorAutoComplete(), TimeZoneAutoComplete(), TabAutoComplete(), HistoryAutoComplete()]
        )
        #else
        self.autoCompleteManager = .init(historyStore: historyStore)
        #endif
        self.historyStore = historyStore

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
        isPrivate: Bool,
        completion: @MainActor @Sendable @escaping ([SearchSuggestion]) -> Void
    ) {
        if query.isEmpty {
            autoCompleteManager.cancel()
            completion([])
            return
        }
        autoCompleteManager.suggestions(
            for: query,
            tabs: tabs.map {
                SearchTab(
                    id: $0.id,
                    title: $0.webViewModel.pageTitle,
                    urlHost: $0.webViewModel.currentURL?.host(),
                    url: $0.webViewModel.currentURL
                )
            },
            searchEngine: searchEngine.rawValue,
            isPrivate: isPrivate,
            searchSuggestionsUseGoogle: searchSuggestionsUseGoogle,
            completion: { suggestions in
                completion(suggestions)
            }
        )
    }


//    public func suggestions(
//        for query: String,
//        with searchEngine: SearchEngine,
//        tabs: [any Tab],
//    ) -> [SearchSuggestion] {
//        suggestionProvider.suggestions(
//            for: query,
//            tabs: tabs,
//            index: suggestionIndex,
//            searchEngine: searchEngine
//        )
//    }
}

extension SearchCoordinator {
    internal func loadSearchHistory() {
        Task { @MainActor in
            await historyStore.load()
            let recent = await historyStore.recent(limit: 2000)
            history = Array(recent.prefix(15))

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
            await historyStore.recordVisit(
                url: url,
                title: title
            )
            
            history = await historyStore.recent(limit: 15)
        }
    }
}
