//
//  NetworkFiltering.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import SwiftUI
import WebKit

struct NetworkFiltering: View {
    @ObservedObject var currentTab: WebViewModel
    @Binding var consoleContent: [String]
    @State var ruleList: WKContentRuleList?

    @State private var compilingRuleList: Bool = false

    var body: some View {
        Button("Compile Test Rule") {
            compileTestRule()
        }
        .buttonStyle(.borderedProminent)
        .disabled(compilingRuleList)

        if compilingRuleList {
            ProgressView()
        }

        if ruleList != nil {
            Text("Compiled RuleList")
            Button("Delete RuleList Compilation") {
                self.ruleList = nil
            }
        }
    }

    private func compileTestRule() {
        if let ruleList {
            currentTab.webView.configuration.userContentController.add(ruleList)
            consoleContent.append("Rule attached to WKWebView")
            currentTab.webView.reload()
            return
        }

        guard let url = Bundle.main.url(
            forResource: "NetworkBlockingRules",
            withExtension: "json",
        ) else {
            consoleContent.append("Error Finding NetworkBlockingRules.json")
            return
        }

        let rules: String
        do {
            rules = try String(contentsOf: url, encoding: .utf8)
        } catch {
            consoleContent.append("Failed to load rules: \(error)")
            return
        }

        compilingRuleList = true
        consoleContent.append("About To Compile Rules")
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "NetworkFilteringTest",
            encodedContentRuleList: rules
        ) { ruleList, error in
            Task { @MainActor in
                self.compilingRuleList = false
            }
            if let error {
                Task { @MainActor in
                    consoleContent.append(
                        "Failed: \(error.localizedDescription)"
                    )
                }

                return
            } else {
                Task { @MainActor in
                    consoleContent.append("No Errors Found")
                }
            }

            guard let ruleList else {
                Task { @MainActor in
                    consoleContent.append("Rule List Was: NIL")
                }
                return
            }

            Task { @MainActor in
                self.ruleList = ruleList
                consoleContent.append("Rule compiled successfully")
                currentTab.webView.configuration.userContentController.add(ruleList)
                consoleContent.append("Rule attached to WKWebView")
                currentTab.webView.reload()
            }
        }
    }
}
