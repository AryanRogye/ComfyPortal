//
//  CalculatorAutoComplete.swift
//  SearchAutoComplete
//
//  Created by Aryan Rogye on 12/14/26.
//

import Foundation

public final class CalculatorAutoComplete: AutoCompleteProvider {

    public init() {
        super.init(name: .calculator)
    }

    @MainActor
    public override func resolveWithCompletion(
        _ input: String,
        tabs: [SearchTab],
        searchEngine: String,
        history: HistoryStore,
        completion: @escaping @MainActor ([SearchSuggestion]) -> Void
    ) {
        let isEquation = input.contains("=")
        let result = isEquation ? Calc.solveLinearEquation(input) : Calc.evaluate(input).map(Calc.format)
        guard let result else {
            completion([])
            return
        }

        let suggestion = SearchSuggestion(
            id: UUID().uuidString,
            title: result,
            kind: .calculator,
            subtitle: "Calculator Result",
            score: AutoCompleteScore.calculator.rawValue
        )

        completion([suggestion])
    }

    public override func resolve(
        _ input: String,
        tabs: [SearchTab],
        searchEngine: String,
        history: HistoryStore,
    ) -> AsyncStream<[SearchSuggestion]> {

        let isEquation = input.contains("=")
        let result = isEquation ? Calc.solveLinearEquation(input) : Calc.evaluate(input).map(Calc.format)
        guard let result else {
            return AsyncStream { continuation in
                continuation.yield([])
                continuation.finish()
            }
        }

        let suggestion = SearchSuggestion(
            id: UUID().uuidString,
            title: result,
            kind: .calculator,
            subtitle: "Calculator Result",
            score: AutoCompleteScore.calculator.rawValue
        )

        return AsyncStream { continuation in
            continuation.yield([suggestion])
            continuation.finish()
        }
    }

}

private struct Calc {
    private static let maximumNestingDepth = 64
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

    /// Solves equations with signed decimal constants and x terms on either side.
    /// For example, `2x + 5 = x + 10` gives 5.
    static func solveLinearEquation(_ input: String) -> String? {
        let sides = input.lowercased().split(separator: "=", omittingEmptySubsequences: false)
        guard sides.count == 2,
              let left = linearTerms(sides[0]),
              let right = linearTerms(sides[1]) else { return nil }
        let coefficient = left.coefficient - right.coefficient
        let constant = right.constant - left.constant
        guard coefficient.isFinite, constant.isFinite else { return nil }
        if coefficient == 0 {
            return constant == 0 ? "Infinitely many solutions" : "No solution"
        }
        let solution = constant / coefficient
        return solution.isFinite ? "x = \(format(solution))" : nil
    }

    static func format(_ value: Double) -> String {
        let text = String(value == 0 ? 0 : value)
        return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
    }

    private static func linearTerms(_ side: Substring) -> (coefficient: Double, constant: Double)? {
        var remaining = side
        guard let terms = readLinearTerms(&remaining, depth: 0), remaining.isEmpty else { return nil }
        return terms
    }

    private static func readLinearTerms(_ remaining: inout Substring, depth: Int) -> (coefficient: Double, constant: Double)? {
        guard depth <= maximumNestingDepth else { return nil }
        var coefficient = 0.0
        var constant = 0.0
        var isFirstTerm = true
        while true {
            if let group = remaining.prefixMatch(of: /^\s*([+-]?)\s*([0-9]+(?:\.[0-9]*)?|\.[0-9]+)?\s*\(/) {
                let (_, sign, number) = group.output
                guard isFirstTerm || !sign.isEmpty else { return nil }
                let magnitude = number.flatMap { Double($0) } ?? 1
                guard magnitude.isFinite else { return nil }
                remaining = remaining[group.range.upperBound...]
                guard let terms = readLinearTerms(&remaining, depth: depth + 1),
                      let closing = remaining.prefixMatch(of: /^\s*\)\s*/) else { return nil }
                remaining = remaining[closing.range.upperBound...]
                guard let divisor = readDivisor(&remaining) else { return nil }
                let multiplier = (sign == "-" ? -magnitude : magnitude) / divisor
                coefficient += multiplier * terms.coefficient
                constant += multiplier * terms.constant
                isFirstTerm = false
                continue
            }

            guard let match = remaining.prefixMatch(of: /^\s*([+-]?)\s*(?:([0-9]+(?:\.[0-9]*)?|\.[0-9]+)\s*(x?)|(x))\s*/) else { break }
            let (_, sign, number, variable, bareVariable) = match.output
            guard isFirstTerm || !sign.isEmpty else { return nil }
            let magnitude = number.flatMap { Double($0) } ?? 1
            guard magnitude.isFinite else { return nil }
            remaining = remaining[match.range.upperBound...]
            guard let divisor = readDivisor(&remaining) else { return nil }
            let value = (sign == "-" ? -magnitude : magnitude) / divisor
            if variable == "x" || bareVariable != nil {
                coefficient += value
            } else {
                constant += value
            }
            isFirstTerm = false
        }
        guard !isFirstTerm, coefficient.isFinite, constant.isFinite else { return nil }
        return (coefficient, constant)
    }

    private static func readDivisor(_ remaining: inout Substring) -> Double? {
        guard let match = remaining.prefixMatch(of: /^\/\s*([+-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+))\s*/) else { return 1 }
        guard let divisor = Double(match.output.1), divisor.isFinite, divisor != 0 else { return nil }
        remaining = remaining[match.range.upperBound...]
        return divisor
    }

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

        guard normalized.contains(where: { "+-*/^".contains($0) }) else { return nil }
        var p = Calc(chars: Array(normalized))
        guard let v = p.expr(depth: 0), p.i == p.chars.count, v.isFinite else { return nil }
        return v
    }

    private init(chars: [Character]) { self.chars = chars }

    private mutating func eat(_ c: Character) -> Bool {
        while i < chars.count, chars[i].isWhitespace { i += 1 }
        guard i < chars.count, chars[i] == c else { return false }
        i += 1
        return true
    }

    private mutating func expr(depth: Int) -> Double? {
        guard var v = term(depth: depth) else { return nil }
        while true {
            if eat("+") { guard let r = term(depth: depth) else { return nil }; v += r }
            else if eat("-") { guard let r = term(depth: depth) else { return nil }; v -= r }
            else { return v }
        }
    }

    private mutating func term(depth: Int) -> Double? {
        guard var v = factor(depth: depth) else { return nil }
        while true {
            if eat("*") { guard let r = factor(depth: depth) else { return nil }; v *= r }
            else if eat("/") {
                guard let r = factor(depth: depth), r != 0 else { return nil }
                v /= r
            }
            else { return v }
        }
    }

    private mutating func factor(depth: Int) -> Double? {
        guard depth <= Self.maximumNestingDepth else { return nil }
        if eat("+") { return factor(depth: depth + 1) }
        if eat("-") { return factor(depth: depth + 1).map { -$0 } }
        return power(depth: depth)
    }

    /// Powers group from the right, so `2^3^2` evaluates as `2^(3^2)`.
    private mutating func power(depth: Int) -> Double? {
        guard let base = primary(depth: depth) else { return nil }
        guard eat("^") else { return base }
        guard let exponent = factor(depth: depth + 1) else { return nil }
        let result = pow(base, exponent)
        return result.isFinite ? result : nil
    }

    private mutating func primary(depth: Int) -> Double? {
        if eat("(") {
            guard let v = expr(depth: depth + 1), eat(")") else { return nil }
            return v
        }
        let start = i
        while i < chars.count, "0123456789.".contains(chars[i]) { i += 1 }
        return Double(String(chars[start..<i]))
    }
}
