//
//  NetworkFilteringService.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import Foundation
import WebKit

@Observable
@MainActor
final class NetworkFilteringService {

    private(set) var ruleList: WKContentRuleList?
    private(set) var compilingRuleList: Bool = false

    enum NetworkFilteringError: LocalizedError {
        case cantFindNetworkBlockingJson
        case failedToLoadNetworkBlockingJson(Error)
        case ruleListWasNil

        var errorDescription: String? {
            switch self {
            case .cantFindNetworkBlockingJson:
                "Cant Find NetworkBlockingRules.json"
            case .failedToLoadNetworkBlockingJson(let error):
                "Failed To Load NetworkBlockingRules.json: \(error.localizedDescription)"
            case .ruleListWasNil:
                "Rule List Was: NIL"
            }
        }
    }

    public func compileNetworkRules(errorCompletion: @escaping (Error?) -> Void) throws {
        /// Rulelist already is compiled so we can reuse this
        if let ruleList {
            return
        }
        let rules = try rulesJson()

        /// Set CompilingRuleList to true
        self.compilingRuleList = true

        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "NetworkFiltering",
            encodedContentRuleList: rules
        ) { ruleList, error in
            Task { @MainActor in
                self.compilingRuleList = false
            }
            if let error {
                errorCompletion(error)
                return
            }

            guard let ruleList else {
                errorCompletion(NetworkFilteringError.ruleListWasNil)
                return
            }

            Task { @MainActor in
                self.ruleList = ruleList
            }
        }
    }

    /// Function Loads `NetworkBlockingRules.Json` and
    /// returns as `String`
    private func rulesJson() throws -> String {
        guard let url = Bundle.main.url(
            forResource: "NetworkBlockingRules",
            withExtension: "json",
        ) else {
            throw NetworkFilteringError.cantFindNetworkBlockingJson
        }

        let rules: String
        do {
            rules = try String(contentsOf: url, encoding: .utf8)
        } catch {
            throw NetworkFilteringError.failedToLoadNetworkBlockingJson(error)
        }

        return rules
    }
}
