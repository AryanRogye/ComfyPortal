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

    /// Rule List
    @State var ruleList: WKContentRuleList?
    @State private var compilingRuleList: Bool = false

    /// Blocked
    @State private var blockedCount = 0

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
                currentTab.webView.configuration.userContentController.removeAllContentRuleLists()
                currentTab.webView.configuration.userContentController.removeScriptMessageHandler(forName: "blockTracker")
                currentTab.webView.configuration.userContentController.removeAllUserScripts()
                self.ruleList = nil
                self.blockedCount = 0
                currentTab.webView.reload()
            }
        }

        Text("Blocked: \(blockedCount)")
    }

    private func compileTestRule() {
        if let ruleList {
            currentTab.webView.configuration.userContentController.add(ruleList)
            consoleContent.append("Rule attached to WKWebView")
            injectErrorListening()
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
                injectErrorListening()
                currentTab.webView.reload()
            }
        }
    }
    private func injectErrorListening() {

        let controller = currentTab.webView.configuration.userContentController
        controller.removeScriptMessageHandler(forName: "blockTracker")
        controller.removeAllUserScripts()

        let js = """
        (function() {
            window.addEventListener('error', function(e) {
                const target = e.target;
                if (target && target.tagName) {
                    const tag = target.tagName.toLowerCase();
                    if (['img', 'script', 'iframe', 'link'].includes(tag)) {
                        const src = target.src || target.href || 'unknown';
                        window.webkit.messageHandlers.blockTracker.postMessage(src);
                    }
                }
            }, true); // true = capture phase, required for resource errors
        })();
        """
        self.blockedCount = 0
        let tracker = BlockTracker { count in
            Task { @MainActor in
                self.blockedCount = count
            }
        }
        controller.add(tracker, name: "blockTracker")
        let script = WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        controller.addUserScript(script)
    }
}

class BlockTracker: NSObject, WKScriptMessageHandler {
    var blockedCount = 0
    let blockCountUpdated: (Int) -> Void

    init(blockCountUpdated: @escaping (Int) -> Void) {
        self.blockCountUpdated = blockCountUpdated
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard message.name == "blockTracker" else { return }
        blockedCount += 1
        blockCountUpdated(blockedCount)
    }
}
