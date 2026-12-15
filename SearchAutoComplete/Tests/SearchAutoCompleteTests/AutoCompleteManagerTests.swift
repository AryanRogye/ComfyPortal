import Foundation
import Testing
@testable import SearchAutoComplete

@MainActor
@Suite
struct AutoCompleteManagerTests {
    @Test func callbackPublishesBeforeRemoteProviderAndIgnoresStaleReplies() {
        let google = ControlledSuggestionsProvider()
        let manager = AutoCompleteManager(folderName: "SearchAutoCompleteTests", providers: [google, CalculatorAutoComplete()])
        var snapshots: [[String]] = []
        for query in ["1+1", "2+2"] {
            manager.suggestionsWithCompletionHandler(
                for: query, tabs: [], searchEngine: "google", isPrivate: false, searchSuggestionsUseGoogle: true
            ) {
                snapshots.append($0.map(\.title))
            }
        }
        #expect(snapshots == [["2"], ["4"]])
        let result = SearchSuggestion(id: "google", title: "Google result", kind: .search, score: 100)
        google.callbacks[0]([result])
        google.callbacks[1]([result])
        #expect(snapshots == [["2"], ["4"], ["4", "Google result"]])
    }

    @Test func publishesOneRankedSnapshotEvenWhenAProviderIsEmpty() async throws {
        let url = try #require(URL(string: "https://example.com"))
        let tab = SearchTab(id: UUID(), title: "2+2", urlHost: url.host, url: url)
        let manager = AutoCompleteManager(
            folderName: "SearchAutoCompleteTests",
            providers: [CalculatorAutoComplete(), TabAutoComplete(), HistoryAutoComplete()]
        )
        var snapshots: [[SearchSuggestion]] = []

        manager.suggestions(for: "2+2", tabs: [tab], searchEngine: "google", isPrivate: false, searchSuggestionsUseGoogle: true) {
            snapshots.append($0)
        }
        await manager.waitForCompletion()

        #expect(snapshots.map { $0.map(\.kind) } == [[.calculator, .openTab]])
    }

    @Test func supersededQueryDoesNotPublish() async {
        let manager = AutoCompleteManager(
            folderName: "SearchAutoCompleteTests",
            providers: [CalculatorAutoComplete()]
        )
        var snapshots: [[String]] = []

        manager.suggestions(for: "1+1", tabs: [], searchEngine: "google", isPrivate: false, searchSuggestionsUseGoogle: true) {
            snapshots.append($0.map(\.title))
        }
        manager.suggestions(for: "2+2", tabs: [], searchEngine: "google", isPrivate: false, searchSuggestionsUseGoogle: true) {
            snapshots.append($0.map(\.title))
        }
        await manager.waitForCompletion()

        #expect(snapshots == [["4"]])
    }

    @Test func privateQuerySkipsGoogleProviderAndStillReturnsCalculatorResult() async {
        let google = ControlledSuggestionsProvider()
        let manager = AutoCompleteManager(
            folderName: "SearchAutoCompleteTests",
            providers: [google, CalculatorAutoComplete()]
        )
        google.reply.continuation.finish()
        var snapshots: [[String]] = []

        manager.suggestions(for: "2+2", tabs: [], searchEngine: "google", isPrivate: true, searchSuggestionsUseGoogle: true) {
            snapshots.append($0.map(\.title))
        }
        await manager.waitForCompletion()

        #expect(snapshots == [["4"]])
        #expect(google.inputs.isEmpty)

        manager.suggestions(for: "regular search", tabs: [], searchEngine: "google", isPrivate: false, searchSuggestionsUseGoogle: true) { _ in }
        await manager.waitForCompletion()

        #expect(google.inputs == ["regular search"])
    }

    @Test func disablingGoogleSuggestionsSkipsSafariProviderOutsidePrivateBrowsing() async {
        let google = ControlledSuggestionsProvider()
        google.reply.continuation.yield([
            SearchSuggestion(id: "google", title: "Google result", kind: .search, score: 100)
        ])
        google.reply.continuation.finish()
        let manager = AutoCompleteManager(
            folderName: "SearchAutoCompleteTests",
            providers: [google, CalculatorAutoComplete()]
        )
        var snapshots: [[String]] = []

        manager.suggestions(
            for: "2+2",
            tabs: [],
            searchEngine: "google",
            isPrivate: false,
            searchSuggestionsUseGoogle: false
        ) {
            snapshots.append($0.map(\.title))
        }
        await manager.waitForCompletion()

        #expect(google.inputs.isEmpty)
        #expect(snapshots == [["4"]])
    }

    @Test func clearingQuerySuppressesAReplyFromAnInFlightProvider() async {
        let google = ControlledSuggestionsProvider()
        let manager = AutoCompleteManager(
            folderName: "SearchAutoCompleteTests",
            providers: [google]
        )
        var snapshots: [[String]] = []

        manager.suggestions(for: "swift", tabs: [], searchEngine: "google", isPrivate: false, searchSuggestionsUseGoogle: true) {
            snapshots.append($0.map(\.title))
        }
        for await _ in google.started.stream {}

        manager.suggestions(for: "", tabs: [], searchEngine: "google", isPrivate: false, searchSuggestionsUseGoogle: true) {
            snapshots.append($0.map(\.title))
        }
        google.reply.continuation.yield([
            SearchSuggestion(id: "late", title: "swift tutorial", kind: .search, score: 100)
        ])
        google.reply.continuation.finish()
        await manager.waitForCompletion()

        #expect(snapshots == [[]])
    }
}

private final class ControlledSuggestionsProvider: AutoCompleteProvider {
    private(set) var callbacks: [@MainActor ([SearchSuggestion]) -> Void] = []
    private(set) var inputs: [String] = []
    let started = AsyncStream<Void>.makeStream()
    let reply = AsyncStream<[SearchSuggestion]>.makeStream()

    init() {
        super.init(name: .safari)
    }

    override func resolveWithCompletion(
        _ input: String,
        tabs: [SearchTab],
        searchEngine: String,
        history: HistoryStore,
        completion: @escaping @MainActor ([SearchSuggestion]) -> Void
    ) {
        callbacks.append(completion)
    }

    override func resolve(
        _ input: String,
        tabs: [SearchTab],
        searchEngine: String,
        history: HistoryStore
    ) -> AsyncStream<[SearchSuggestion]> {
        inputs.append(input)
        started.continuation.finish()
        return reply.stream
    }
}
