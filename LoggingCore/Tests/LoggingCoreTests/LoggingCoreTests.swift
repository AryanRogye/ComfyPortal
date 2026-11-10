import Foundation
import Testing
@testable import LoggingCore

@Test @MainActor
func capturesEntriesAndKeepsNewestWithinCapacity() {
    let core = LoggingCore(capacity: 2)
    let date = Date(timeIntervalSince1970: 123)
    core.log("first", category: "Startup")
    core.log("second", category: "Network", level: .error, date: date)
    core.log("third", category: "Startup")

    #expect(core.logs.map(\.message) == ["second", "third"])
    #expect(core.logs[0].category == "Network")
    #expect(core.logs[0].level == .error)
    #expect(core.logs[0].date == date)
    #expect(Set(core.logs.map(\.id)).count == 2)
    core.clear()
    #expect(core.logs.isEmpty)
}
