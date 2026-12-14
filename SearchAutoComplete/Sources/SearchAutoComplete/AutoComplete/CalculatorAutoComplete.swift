//
//  CalculatorAutoComplete.swift
//  SearchAutoComplete
//
//  Created by Aryan Rogye on 12/14/26.
//

import Foundation

public final class CalculatorAutoComplete: AutoCompleteProvider {

    public override func resolve(
        _ input: String,
        tabs: [SearchTab],
        searchEngine: String,
        history: HistoryStore,
    ) -> AsyncStream<[SearchSuggestion]> {

        guard let result = Calc.evaluate(input) else {
            return AsyncStream { continuation in
                continuation.yield([])
                continuation.finish()
            }
        }
        let title = String(result == 0 ? 0 : result)

        let suggestion = SearchSuggestion(
            id: UUID().uuidString,
            title: title.hasSuffix(".0") ? String(title.dropLast(2)) : title,
            kind: .calculator,
            subtitle: "Calculator Result",
            score: 1000
        )

        return AsyncStream { continuation in
            continuation.yield([suggestion])
            continuation.finish()
        }
    }

}

private struct Calc {
    private static let wordOrSymbol = try! NSRegularExpression(
        pattern: #"\b[a-z]+(?:\s+by\b)?|[\u2212\u00D7\u00F7]"#
    )
    private static let replacements: [String: String] = [
        "zero": "0", "one": "1", "two": "2", "three": "3", "four": "4",
        "five": "5", "six": "6", "seven": "7", "eight": "8", "nine": "9",
        "ten": "10", "eleven": "11", "twelve": "12", "thirteen": "13",
        "fourteen": "14", "fifteen": "15", "sixteen": "16", "seventeen": "17",
        "eighteen": "18", "nineteen": "19", "twenty": "20",
        "plus": "+", "minus": "-", "negative": "-", "times": "*",
        "multiplied by": "*", "divided by": "/", "−": "-", "×": "*", "÷": "/",
    ]

    private let chars: [Character]
    private var i = 0

    static func evaluate(_ input: String) -> Double? {
        let input = input.lowercased()
        var normalized = ""
        var start = input.startIndex
        for match in wordOrSymbol.matches(in: input, range: NSRange(input.startIndex..., in: input)) {
            guard let range = Range(match.range, in: input) else { return nil }
            normalized += input[start..<range.lowerBound]
            let word = input[range].split(whereSeparator: \.isWhitespace).joined(separator: " ")
            guard let replacement = replacements[word] else { return nil }
            normalized += " " + replacement + " "
            start = range.upperBound
        }
        normalized += input[start...]

        guard normalized.contains(where: { "+-*/".contains($0) }) else { return nil }
        var p = Calc(chars: Array(normalized))
        guard let v = p.expr(), p.i == p.chars.count, v.isFinite else { return nil }
        return v
    }

    private init(chars: [Character]) { self.chars = chars }

    private mutating func eat(_ c: Character) -> Bool {
        while i < chars.count, chars[i].isWhitespace { i += 1 }
        guard i < chars.count, chars[i] == c else { return false }
        i += 1
        return true
    }

    private mutating func expr() -> Double? {
        guard var v = term() else { return nil }
        while true {
            if eat("+") { guard let r = term() else { return nil }; v += r }
            else if eat("-") { guard let r = term() else { return nil }; v -= r }
            else { return v }
        }
    }

    private mutating func term() -> Double? {
        guard var v = factor() else { return nil }
        while true {
            if eat("*") { guard let r = factor() else { return nil }; v *= r }
            else if eat("/") {
                guard let r = factor(), r != 0 else { return nil }
                v /= r
            }
            else { return v }
        }
    }

    private mutating func factor() -> Double? {
        if eat("+") { return factor() }
        if eat("-") { return factor().map { -$0 } }
        if eat("(") {
            guard let v = expr(), eat(")") else { return nil }
            return v
        }
        let start = i
        while i < chars.count, "0123456789.".contains(chars[i]) { i += 1 }
        return Double(String(chars[start..<i]))
    }
}
