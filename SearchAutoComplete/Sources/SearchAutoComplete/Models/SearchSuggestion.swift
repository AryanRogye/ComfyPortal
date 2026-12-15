//
//  SearchSuggestion.swift
//  SearchAutoComplete
//
//  Created by Aryan Rogye on 12/14/26.
//

import Foundation

public enum SearchSuggestionKind: String, Sendable {
    case search = "Search"
    case calculator = "Calculator"
    case timeZone = "Local Time"
    case openTab = "Open Tab"
    case history = "History"
}

/// A single row shown in the omnibar suggestion popup.
///
/// The provider creates these from multiple sources: open tabs, history,
/// direct URLs, and search actions. The UI only needs this one shape.
///
/// Example:
///     SearchSuggestion(
///         id: "open-tab-UUID",
///         kind: .openTab,
///         title: "GitHub",
///         subtitle: "https://github.com",
///         url: URL(string: "https://github.com"),
///         tabID: tab.id,
///         score: 1100
///     )
public struct SearchSuggestion: Identifiable, Hashable, Sendable {
    /// Stable row ID used by SwiftUI selection/highlighting.
    public let id: String

    /// Primary text shown in the row.
    public var title: String

    /// Kind of search suggestion
    public var kind: SearchSuggestionKind

    /// Secondary text shown below the title, usually a URL or action label.
    public var subtitle: String?

    /// Destination URL for history, direct URL, and search rows.
    public var url: URL?

    /// Raw search text for `.search` rows.
    public var query: String?

    /// Ranking score. Higher scores appear first.
    public var score: Int

    public init(
        id: String,
        title: String,
        kind: SearchSuggestionKind,
        subtitle: String? = nil,
        url: URL? = nil,
        query: String? = nil,
        score: Int
    ) {
        self.id = id
        self.title = title
        self.kind = kind
        self.subtitle = subtitle
        self.url = url
        self.query = query
        self.score = score
    }
}
