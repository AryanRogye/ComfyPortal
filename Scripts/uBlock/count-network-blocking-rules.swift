#!/usr/bin/env swift

import Foundation

let arguments = CommandLine.arguments.dropFirst()

guard arguments.count <= 1 else {
    fputs("Usage: count-network-blocking-rules.swift [rules.json]\n", stderr)
    exit(2)
}

let scriptURL = URL(fileURLWithPath: #filePath)
let projectRoot = scriptURL
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
let defaultRulesURL = projectRoot
    .appending(path: "Shared/Features/WebKit/NetworkFiltering/NetworkBlockingRules.json")
let rulesURL = arguments.first.map { URL(fileURLWithPath: $0) } ?? defaultRulesURL

do {
    let data = try Data(contentsOf: rulesURL)
    guard let rules = try JSONSerialization.jsonObject(with: data) as? [Any] else {
        fputs("Expected a top-level JSON array in \(rulesURL.path)\n", stderr)
        exit(1)
    }

    print("\(rules.count) rules")
} catch {
    fputs("Failed to count rules in \(rulesURL.path): \(error.localizedDescription)\n", stderr)
    exit(1)
}
