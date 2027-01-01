import Foundation
import SearchAutoComplete
import Testing
@testable import ComfyPortal

@MainActor
struct SearchCoordinatorTests {
    @Test func `Profiles persist and restore independent search histories`() async throws {
        let firstName = UUID().uuidString
        let secondName = UUID().uuidString
        let directory = URL.applicationSupportDirectory.appending(path: "ComfyPortal", directoryHint: .isDirectory)
        let files = [firstName, secondName].map { directory.appending(path: "\($0).SearchHistory.json") }
        defer {
            for file in files {
                try? FileManager.default.removeItem(at: file)
            }
        }

        let firstURL = try #require(URL(string: "https://example.com/first"))
        let secondURL = try #require(URL(string: "https://example.com/second"))
        let first = SearchCoordinator(profileName: firstName)
        let second = SearchCoordinator(profileName: secondName)

        first.recordHistoryVisit(url: firstURL, title: "First", isPrivate: false)
        second.recordHistoryVisit(url: secondURL, title: "Second", isPrivate: false)

        let saveDeadline = ContinuousClock.now + .seconds(5)
        while !files.allSatisfy({ FileManager.default.fileExists(atPath: $0.path) }), ContinuousClock.now < saveDeadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        try #require(files.allSatisfy { FileManager.default.fileExists(atPath: $0.path) })

        let restoredFirst = SearchCoordinator(profileName: firstName)
        let restoredSecond = SearchCoordinator(profileName: secondName)
        let restoreDeadline = ContinuousClock.now + .seconds(5)
        while (restoredFirst.history.isEmpty || restoredSecond.history.isEmpty), ContinuousClock.now < restoreDeadline {
            try await Task.sleep(for: .milliseconds(50))
        }

        #expect(restoredFirst.history.map(\.url) == [firstURL])
        #expect(restoredSecond.history.map(\.url) == [secondURL])
    }
}
