import Testing
@testable import SearchAutoComplete

@MainActor
@Suite
struct CalculatorSuggestionsTests {
    @Test func testCalculatorAutoComplete() async throws {
        let manager = AutoCompleteManager(
            folderName: "ComfyPortal",
            providers: [CalculatorAutoComplete()]
        )
        let results = await manager.suggestions(
            for: "Two Plus Two",
            tabs: [],
            isPrivate: false,
            searchSuggestionsUseGoogle: false,
            searchEngine: "google"
        )

        #expect(!results.isEmpty)
        #expect(results.contains(where: { $0.title == "4" }))
    }

    @Test(arguments: [
        ("2+3*4", "14"),
        ("4 / 2 + 1", "3"),
        ("2 * 3^2 + 1", "19"),
        ("2^3^2", "512"),
        ("-2^2", "-4"),
        ("(-2)^2", "4"),
        ("2^-2", "0.25"),
        ("2x + 5 = 10", "x = 2.5"),
        ("2(x + 3) = 14", "x = 4"),
        ("x / 2 = 10", "x = 20"),
        ("(x + 2) / 2 = 10", "x = 18"),
        ("2x = 2x", "Infinitely many solutions"),
        ("2x = 2x + 1", "No solution"),
        ("-(2(x - 1) + 3) = 5", "x = -3"),
        ("2x + 5 = x + 10", "x = 5"),
        ("10 = -x + 5", "x = -5"),
        ("(two plus 3) × four", "20"),
        ("twelve divided by two minus one", "5"),
        ("7 ÷ 2", "3.5"),
        ("3 minus negative two", "5"),
        ("+2 − 2", "0"),
        (String(repeating: "(", count: 14) + "1+2" + String(repeating: ")", count: 14), "3"),
        ("six multiplied by 2", "12"),
    ])
    func calculatorAcceptsSymbolsWordsAndMixedExpressions(input: String, expected: String) async {
        let results = await AutoCompleteManager(folderName: "ComfyPortal", providers: [CalculatorAutoComplete()]).suggestions(
            for: input,
            tabs: [],
            isPrivate: false,
            searchSuggestionsUseGoogle: false,
            searchEngine: "google"
        )
        #expect(results.map(\.title).contains(where: { $0 == expected }))
    }

    @Test(arguments: [
        "two", "one two + 3", "1 2 + 3", "2 plus", "0 / (1 / 0)", "cats plus dogs", "2^", "0^-1",
        "2x + 5 =", "x^2 = 4", "2x 5 = 10",
        "2(x + 3 = 14", "x(x + 3) = 14", "x / 0 = 10", "2 / x = 10",
        String(repeating: "(", count: 2_000) + "1+2" + String(repeating: ")", count: 2_000),
        String(repeating: "-", count: 2_000) + "2",
        String(repeating: "1^", count: 2_000) + "1",
        String(repeating: "(", count: 2_000) + "x" + String(repeating: ")", count: 2_000) + "=2"
    ])
    func calculatorIgnoresIncompleteOrInvalidExpressions(input: String) async {
        let results = await AutoCompleteManager(folderName: "ComfyPortal", providers: [CalculatorAutoComplete()]).suggestions(
            for: input,
            tabs: [],
            isPrivate: false,
            searchSuggestionsUseGoogle: false,
            searchEngine: "google"
        )
        #expect(!results.contains(where: { $0.kind == .calculator }))
    }
}
