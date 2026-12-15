import Foundation
import Testing
@testable import SearchAutoComplete

@Suite
struct TimeZoneSuggestionsTests {
    @Test(arguments: ["time in Tokyo", "  TIME  IN  JAPAN  ", "time in Asia/Tokyo"])
    func resolvesTokyoTime(input: String) {
        let date = Date(timeIntervalSince1970: 0)
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.timeZone = TimeZone(secondsFromGMT: 9 * 3600)

        let results = TimeZoneAutoComplete().suggestions(for: input, at: date)

        #expect(results.map(\.id) == ["timezone-Asia/Tokyo"])
        #expect(results.map(\.title) == [formatter.string(from: date)])
        #expect(results.map(\.subtitle) == ["Tokyo"])
        #expect(results.map(\.kind) == [.timeZone])
    }

    @Test(arguments: ["Tokyo", "time in", "time in Atlantis"])
    func ignoresUnrecognizedQueries(input: String) {
        #expect(TimeZoneAutoComplete().suggestions(for: input, at: .now).isEmpty)
    }
}
