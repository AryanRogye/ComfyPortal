import Foundation
import Testing
@testable import SearchAutoComplete

@MainActor
@Suite
struct HistorySuggestionsTests {
    @Test func deletingARecordLeavesOtherHistoryIntact() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let deleted = HistoryRecord(url: try #require(URL(string: "https://example.com/deleted")))
        let retained = HistoryRecord(url: try #require(URL(string: "https://example.com/retained")))
        let store = HistoryStore(
            fileURL: directory.appending(path: "SearchHistory.json"),
            folderName: "SearchAutoCompleteTests",
            records: [deleted, retained]
        )
        defer { try? FileManager.default.removeItem(at: directory) }

        await store.deleteRecord(deleted)

        #expect(await store.recent(limit: 10) == [retained])
    }

    @Test(arguments: [
        ("https://gmail.com", SearchSuggestionKind.openTab),
        ("https://mail.google.com/mail/u/0/", SearchSuggestionKind.history)
    ])
    func gmailQueryReturnsOneSuggestionWhenTheInboxIsOpen(address: String, expectedKind: SearchSuggestionKind) async throws {
        let url = try #require(URL(string: address))
        let tab = SearchTab(id: UUID(), title: "Inbox (5)", urlHost: url.host, url: url)
        let store = HistoryStore(folderName: "SearchAutoCompleteTests", records: [HistoryRecord(url: url, title: "Gmail")])
        let manager = AutoCompleteManager(historyStore: store, providers: [TabAutoComplete(), HistoryAutoComplete()])

        let results = await manager.suggestions(
            for: " Gmail ", tabs: [tab], isPrivate: false, searchSuggestionsUseGoogle: false, searchEngine: "google"
        )

        #expect(results.map(\.kind) == [expectedKind])
        #expect(results.map(\.url) == [url])
    }

    @Test func matchesTitlesAndURLsAndRanksFrequentVisitsFirst() async throws {
        let docsURL = try #require(URL(string: "https://example.com/docs"))
        let tutorialURL = try #require(URL(string: "https://example.com/swift"))
        let unrelatedURL = try #require(URL(string: "https://example.com/home"))
        var docs = HistoryRecord(url: docsURL, title: "Swift Docs", visitedAt: .distantPast)
        docs.recordVisit(url: docsURL, title: nil, visitedAt: .distantPast)
        let tutorial = HistoryRecord(url: tutorialURL, title: "Tutorial")
        let unrelated = HistoryRecord(url: unrelatedURL, title: "Home")
        let store = HistoryStore(folderName: "SearchAutoCompleteTests", records: [docs, tutorial, unrelated])
        let manager = AutoCompleteManager(historyStore: store, providers: [HistoryAutoComplete()])

        let results = await manager.suggestions(for: "  sWiFt ", tabs: [], isPrivate: false, searchSuggestionsUseGoogle: false, searchEngine: "google")

        #expect(results.map(\.title) == ["Swift Docs", "Tutorial"])
        #expect(results.map(\.kind) == [.history, .history])
        #expect(results.map(\.score) == [900, 800])
        let first = try #require(results.first)
        #expect(first.id == "history-https://example.com/docs")
        #expect(first.url == docsURL)
        #expect(first.subtitle == "example.com/docs")
    }

    @Test func blankQueryReturnsEightRecentEntriesAfterExcludingOpenTabs() async throws {
        let records = try (0..<10).map { index in
            let url = try #require(URL(string: "https://example.com/page/\(index)"))
            return HistoryRecord(url: url, visitedAt: Date(timeIntervalSince1970: Double(index)))
        }
        let openURL = try #require(URL(string: "https://example.com/page/9#section"))
        let openTab = SearchTab(id: UUID(), title: nil, urlHost: openURL.host, url: openURL)
        let store = HistoryStore(folderName: "SearchAutoCompleteTests", records: records)
        let manager = AutoCompleteManager(historyStore: store, providers: [HistoryAutoComplete()])

        let results = await manager.suggestions(for: " ", tabs: [openTab], isPrivate: false, searchSuggestionsUseGoogle: false, searchEngine: "google")

        #expect(results.map(\.url) == records[1...8].reversed().map(\.url))
        #expect(results.allSatisfy { $0.title == "example.com" })
    }
}
