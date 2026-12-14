import Foundation
import Testing
@testable import SearchAutoComplete

@MainActor
@Suite
struct AutoCompleteManagerTests {
    @Test func publishesOneRankedSnapshotEvenWhenAProviderIsEmpty() async throws {
        let url = try #require(URL(string: "https://example.com"))
        let tab = SearchTab(id: UUID(), title: "2+2", urlHost: url.host, url: url)
        let manager = AutoCompleteManager(
            folderName: "SearchAutoCompleteTests",
            providers: [CalculatorAutoComplete(), TabAutoComplete(), HistoryAutoComplete()]
        )
        var snapshots: [[SearchSuggestion]] = []

        manager.suggestions(for: "2+2", tabs: [tab], searchEngine: "google") {
            snapshots.append($0)
        }
        await manager.waitForCompletion()

        #expect(snapshots.map { $0.map(\.kind) } == [[.openTab, .calculator]])
    }

    @Test func supersededQueryDoesNotPublish() async {
        let manager = AutoCompleteManager(
            folderName: "SearchAutoCompleteTests",
            providers: [CalculatorAutoComplete()]
        )
        var snapshots: [[String]] = []

        manager.suggestions(for: "1+1", tabs: [], searchEngine: "google") {
            snapshots.append($0.map(\.title))
        }
        manager.suggestions(for: "2+2", tabs: [], searchEngine: "google") {
            snapshots.append($0.map(\.title))
        }
        await manager.waitForCompletion()

        #expect(snapshots == [["4"]])
    }
}
