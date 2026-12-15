//
//  SafariSuggestionTests.swift
//  SearchAutoComplete
//
//  Created by Aryan Rogye on 12/14/26.
//

import Foundation
import Testing
@testable import SearchAutoComplete

@Suite
struct SafariSuggestionTests {
    @Test func returnsSearchSuggestionsInResponseOrder() async throws {
        let batches = await resolve("café & tea")
        #expect(batches.count == 1)
        let suggestions = try #require(batches.first)
        #expect(suggestions.map(\.title) == ["café & tea near me", "café & tea menu"])
        #expect(suggestions.map(\.id) == ["google:café & tea near me", "google:café & tea menu"])
        #expect(suggestions.map(\.kind) == [.search, .search])
        #expect(suggestions.map(\.score) == [800, 790])
    }

    @Test(arguments: ["empty results", "invalid JSON", "HTTP error", "network error"])
    func yieldsOneEmptyBatchWhenSuggestionsAreUnavailable(input: String) async {
        let batches = await resolve(input)
        #expect(batches == [[]])
    }

    private func resolve(_ input: String) async -> [[SearchSuggestion]] {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SafariSuggestionURLProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }

        let provider = SafariAutoCompelete(session: session)
        var batches: [[SearchSuggestion]] = []
        let history = HistoryStore(folderName: "SearchAutoCompleteTests")
        for await batch in provider.resolve(input, tabs: [], searchEngine: "google", history: history) {
            batches.append(batch)
        }
        return batches
    }
}

private final class SafariSuggestionURLProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme == "https",
              components.host == "clients1.google.com",
              components.path == "/complete/search",
              let items = components.queryItems,
              items.contains(URLQueryItem(name: "client", value: "iphonesafari")),
              items.contains(URLQueryItem(name: "json", value: "t")),
              items.contains(URLQueryItem(name: "nolabels", value: "t")),
              let query = items.first(where: { $0.name == "q" })?.value else {
            Issue.record("Unexpected Safari suggestion request")
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }

        let statusCode: Int
        let body: String
        switch query {
        case "café & tea":
            statusCode = 200
            body = #"["café & tea", ["café & tea near me", "café & tea menu"], [], {}]"#
        case "empty results":
            statusCode = 200
            body = #"["empty results", []]"#
        case "invalid JSON":
            statusCode = 200
            body = "invalid JSON"
        case "HTTP error":
            statusCode = 503
            body = #"["HTTP error", ["unavailable"]]"#
        case "network error":
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        default:
            Issue.record("Unexpected Safari suggestion query: \(query)")
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }

        let response = HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
