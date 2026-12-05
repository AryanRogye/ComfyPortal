import Foundation
import LoggingCore
import Testing
@testable import ComfyPortal

struct AppLogsViewTests {
    @Test func `Filtering matches a category or message and can require an error`() {
        let retry = LogEntry(date: .now, category: "Navigation", level: .notice, message: "Automatic reload requested")
        let crash = LogEntry(date: .now, category: "Navigation", level: .error, message: "Content process terminated")
        let fault = LogEntry(date: .now, category: "Storage", level: .fault, message: "Write failed")

        #expect(retry.matchesLogFilter(query: "navigation", errorsOnly: false))
        #expect(retry.matchesLogFilter(query: "RELOAD", errorsOnly: false))
        #expect(!retry.matchesLogFilter(query: "navigation", errorsOnly: true))
        #expect(crash.matchesLogFilter(query: "navigation", errorsOnly: true))
        #expect(fault.matchesLogFilter(query: "", errorsOnly: true))
        #expect(!fault.matchesLogFilter(query: "navigation", errorsOnly: true))
    }

    @Test func `Copied entries include a timestamp and their diagnostic context`() {
        let entry = LogEntry(
            date: Date(timeIntervalSince1970: 0),
            category: "Navigation",
            level: .error,
            message: "Content process terminated"
        )

        #expect(entry.logClipboardLine == "1970-01-01T00:00:00Z [error] [Navigation] Content process terminated")
    }
}
