//
//  SearchSuggestionsList.swift
//  ComfyBrowser
//
//  Created by Aryan Rogye on 5/16/26.
//

import AppKit
import SwiftUI
import SearchAutoComplete

/// Renders the omnibar suggestion popup content.
///
/// This is the SwiftUI entry point into an AppKit `NSCollectionView`, matching
/// the sidebar's architecture. AppKit owns fast row reuse and scrolling, while
/// each row remains a SwiftUI `SearchSuggestionRow`.
///
/// Example:
///     Pressing Down in `TopBar` changes `highlightedID`, and this list redraws
///     the matching row as highlighted.
struct SearchSuggestionsList: NSViewRepresentable {
    
    var faviconService: FaviconService
    var suggestions: [SearchSuggestion]
    var highlightedID: SearchSuggestion.ID? = nil
    var foregroundStyle: Color = .black
    var secondaryStyle: Color = .gray
    var onSelect: (SearchSuggestion) -> Void
}

// MARK: - Coordinator Creation
extension SearchSuggestionsList {
    func makeCoordinator() -> SearchSuggestionCollectionCoordinator {
        SearchSuggestionCollectionCoordinator(
            faviconService: faviconService,
            suggestions: suggestions,
            highlightedID: highlightedID,
            foregroundStyle: foregroundStyle,
            secondaryStyle: secondaryStyle,
            onSelect: onSelect
        )
    }
}

// MARK: - Make
extension SearchSuggestionsList {
    func makeNSView(context: Context) -> SearchSuggestionScrollView {
        context.coordinator.suggestions = suggestions
        context.coordinator.highlightedID = highlightedID
        
        let scrollView = SearchSuggestionScrollView()
        /// set delegates
        scrollView.collectionView.dataSource = context.coordinator
        scrollView.collectionView.delegate = context.coordinator
        scrollView.reloadData(itemCount: suggestions.count)
        
        return scrollView
    }
}

// MARK: - Update
extension SearchSuggestionsList {
    func updateNSView(
        _ nsView: SearchSuggestionScrollView,
        context: Context
    ) {
        let coordinator = context.coordinator
        let previousSuggestions = coordinator.suggestions
        let previousHighlight = coordinator.highlightedID
        coordinator.faviconService = faviconService
        coordinator.suggestions = suggestions
        coordinator.highlightedID = highlightedID
        coordinator.onSelect = onSelect

        if previousSuggestions != suggestions {
            let changes = suggestions.difference(from: previousSuggestions)
            if changes.removals.isEmpty, previousHighlight == highlightedID {
                let insertedIndexes = changes.insertions.compactMap { change -> IndexPath? in
                    guard case let .insert(offset, _, _) = change else { return nil }
                    return IndexPath(item: offset, section: 0)
                }
                nsView.insertItems(at: Set(insertedIndexes), itemCount: suggestions.count)
            } else {
                nsView.reloadData(itemCount: suggestions.count)
            }
        } else if previousHighlight != highlightedID {
            let changedIDs = [previousHighlight, highlightedID].compactMap { $0 }
            let changedIndexes = suggestions.enumerated().compactMap { index, suggestion in
                changedIDs.contains(suggestion.id)
                    ? IndexPath(item: index, section: 0)
                    : nil
            }
            nsView.collectionView.reloadItems(at: Set(changedIndexes))
        }
        if let highlightedID,
           let index = suggestions.firstIndex(where: { $0.id == highlightedID }) {
            // SwiftUI may resize the popup after this update. Scroll on the next
            // main-actor turn, once the collection view has its final viewport.
            Task { @MainActor [weak nsView, weak coordinator = context.coordinator] in
                await Task.yield()
                guard coordinator?.highlightedID == highlightedID else { return }
                nsView?.scrollToItem(at: index)
            }
        }
    }
}

#Preview {
    SearchSuggestionsList(
        faviconService: FaviconService(),
        suggestions: [
            SearchSuggestion(
                id: "tab",
                title: "GitHub",
                kind: .openTab,
                subtitle: "github.com",
                url: URL(string: "https://github.com"),
                score: 1
            ),
            SearchSuggestion(
                id: "search",
                title: "swiftui search",
                kind: .search,
                subtitle: "Search with DuckDuckGo",
                url: URL(string: "https://duckduckgo.com/?q=swiftui%20search"),
                query: "swiftui search",
                score: 1
            )
        ],
        highlightedID: "tab",
        onSelect: { _ in }
    )
    .frame(width: 520)
    .padding()
}
