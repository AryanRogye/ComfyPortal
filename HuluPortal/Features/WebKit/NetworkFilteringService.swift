//
//  NetworkFilteringService.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import Foundation
import WebKit

@MainActor
final class NetworkFilteringService {

    private(set) var ruleList: WKContentRuleList?
    private static let networkFilteringIdentifier: String = "com.aryanrogye.HuluPortal.network-blocking"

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

    public func compileNetworkRules(completionHandler: @escaping (WKContentRuleList?, Error?) -> Void) {

        /// Rulelist already is compiled so we can reuse this
        if let ruleList {
            completionHandler(ruleList, nil)
            return
        }

        /// Check Existing NetworkFiltering
        checkExistingNetworkFiltering { ruleList, error in
            /// if we have a error or ruleList is NIL
            /// we continue on with our compilation
            if error != nil || ruleList == nil {

                let rules: String
                do {
                    rules = try self.rulesJson()
                } catch {
                    completionHandler(nil, error)
                    return
                }

                WKContentRuleListStore.default().compileContentRuleList(
                    forIdentifier: Self.networkFilteringIdentifier,
                    encodedContentRuleList: rules
                ) { ruleList, error in
                    if let error {
                        completionHandler(nil, error)
                        return
                    }

                    guard let ruleList else {
                        completionHandler(nil, NetworkFilteringError.ruleListWasNil)
                        return
                    }

                    Task { @MainActor in
                        self.ruleList = ruleList
                        completionHandler(ruleList, nil)
                    }
                }


            } else {
                Task { @MainActor in
                    self.ruleList = ruleList
                    completionHandler(ruleList, nil)
                }
            }
        }
    }

    private func checkExistingNetworkFiltering(completionHandler: @escaping (WKContentRuleList?, Error?) -> Void) {
        WKContentRuleListStore.default().lookUpContentRuleList(
            forIdentifier: Self.networkFilteringIdentifier
        ) { ruleList, error in
            completionHandler(ruleList, error)
        }
    }

    /// Function Loads `NetworkBlockingRules.Json` and
    /// returns as `String`
    private nonisolated func rulesJson() throws -> String {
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
