import Foundation
import Testing
@testable import SearchAutoComplete

@MainActor
@Suite
struct TabSuggestionsTests {
    @Test func scoresExactPrefixAndSubstringMatchesCaseInsensitively() async throws {
        let url = try #require(URL(string: "https://example.com"))
        let exact = SearchTab(id: UUID(), title: "Swift", urlHost: url.host, url: url)
        let prefix = SearchTab(id: UUID(), title: "Swift Documentation", urlHost: url.host, url: url)
        let substring = SearchTab(id: UUID(), title: "Learn Swift", urlHost: url.host, url: url)
        let unrelated = SearchTab(id: UUID(), title: "Home", urlHost: url.host, url: url)

        let results = await suggestions(for: "sWiFt", tabs: [exact, prefix, substring, unrelated])

        #expect(results.map(\.title) == ["Swift", "Swift Documentation", "Learn Swift"])
        #expect(results.map(\.score) == [950, 925, 900])
        let first = try #require(results.first)
        #expect(first.id == "open-tab-\(exact.id.uuidString)")
        #expect(first.kind == .openTab)
        #expect(first.subtitle == url.absoluteString)
        #expect(first.url == url)
    }

    @Test func matchesTheURLWhenTheTitleDoesNotMatch() async throws {
        let url = try #require(URL(string: "https://example.com/swift"))
        let tab = SearchTab(id: UUID(), title: "Programming Guide", urlHost: url.host, url: url)

        let results = await suggestions(for: url.absoluteString, tabs: [tab])

        #expect(results.map(\.title) == ["Programming Guide"])
        #expect(results.map(\.score) == [950])
    }

    @Test func emptyQueryReturnsTabsWithURLsAndUsesFallbackTitles() async throws {
        let url = try #require(URL(string: "https://example.com/guide"))
        let hostOnly = SearchTab(id: UUID(), title: nil, urlHost: "example.com", url: url)
        let urlOnly = SearchTab(id: UUID(), title: nil, urlHost: nil, url: url)
        let missingURL = SearchTab(id: UUID(), title: "Unavailable", urlHost: nil, url: nil)

        let results = await suggestions(for: "", tabs: [hostOnly, urlOnly, missingURL])

        #expect(results.map(\.title) == ["example.com", url.absoluteString])
        #expect(results.map(\.score) == [850, 850])
    }

    private func suggestions(for input: String, tabs: [SearchTab]) async -> [SearchSuggestion] {
        await AutoCompleteManager(folderName: "ComfyPortal", providers: [TabAutoComplete()]).suggestions(
            for: input,
            tabs: tabs,
            isPrivate: false,
            searchSuggestionsUseGoogle: false,
            searchEngine: "google"
        )
    }
}
