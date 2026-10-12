#!/usr/bin/env swift

import Foundation
import WebKit

guard CommandLine.arguments.count == 2 else {
    fputs("Usage: validate-network-blocking-rules.swift <rules.json>\n", stderr)
    exit(2)
}

let rulesURL = URL(fileURLWithPath: CommandLine.arguments[1])
let rules = try String(contentsOf: rulesURL, encoding: .utf8)
let semaphore = DispatchSemaphore(value: 0)
var exitCode: Int32 = 1

WKContentRuleListStore.default().compileContentRuleList(
    forIdentifier: "ComfyPortalNetworkBlockingRulesValidation",
    encodedContentRuleList: rules
) { ruleList, error in
    if let error {
        fputs("WebKit validation failed: \(error)\n", stderr)
    } else if ruleList != nil {
        print("WebKit validation passed")
        exitCode = 0
    } else {
        fputs("WebKit returned neither a rule list nor an error\n", stderr)
    }
    semaphore.signal()
}

while semaphore.wait(timeout: .now() + 0.05) == .timedOut {
    RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.05))
}

exit(exitCode)
