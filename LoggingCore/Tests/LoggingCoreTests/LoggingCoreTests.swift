import Foundation
import Testing
@testable import LoggingCore

@MainActor
struct LoggingCoreTests {
    @Test func `New entries appear in order without refreshing logs`() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let logging = LoggingCore(logsURL: directory)
        defer { try? FileManager.default.removeItem(at: directory) }

        logging.log("first", category: "Test")
        logging.log("second", category: "Test")

        let deadline = ContinuousClock.now + .seconds(5)
        while logging.userLogs.values.first?.count != 2 && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }

        #expect(logging.userLogs.values.first?.map(\.message) == ["first", "second"])
    }

    @Test func `Reloading while entries are written keeps every entry once`() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let logging = LoggingCore(logsURL: directory)
        defer { try? FileManager.default.removeItem(at: directory) }

        logging.log("before reload", category: "Test")
        logging.loadLogs()
        logging.log("after reload", category: "Test")

        let deadline = ContinuousClock.now + .seconds(5)
        while logging.userLogs.values.first?.last?.message != "after reload" && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }

        #expect(logging.userLogs.values.first?.map(\.message) == ["before reload", "after reload"])
    }
}

