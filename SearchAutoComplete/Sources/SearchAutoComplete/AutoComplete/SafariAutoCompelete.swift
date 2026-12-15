//
//  SafariAutoCompelete.swift
//  SearchAutoComplete
//
//  Created by Aryan Rogye on 12/14/26.
//

import Foundation

public final class SafariAutoCompelete: AutoCompleteProvider {

    private let urlString = "https://clients1.google.com/complete/search"
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
        super.init(name: .safari)
    }

    struct Response: Decodable {
        let query: String
        let results: [String]

        /// Response is unkeyed
        init(from decoder: Decoder) throws {
            var container = try decoder.unkeyedContainer()

            query = try container.decode(String.self)
            results = try container.decode([String].self)
        }
    }

    @MainActor
    public override func resolveWithCompletion(
        _ input: String,
        tabs: [SearchTab],
        searchEngine: String,
        history: HistoryStore,
        completion: @escaping @MainActor ([SearchSuggestion]) -> Void
    ) {
        guard var components = URLComponents(string: urlString) else {
            completion([])
            return
        }
        components.queryItems = [
            URLQueryItem(name: "json", value: "t"),
            URLQueryItem(name: "nolabels", value: "t"),
            URLQueryItem(name: "client", value: "iphonesafari"),
            URLQueryItem(name: "q", value: input)
        ]

        guard let url = components.url else {
            completion([])
            return
        }

        session.dataTask(with: url) { data, response, error in
            guard error == nil,
                  let data,
                  let response = response as? HTTPURLResponse,
                  response.statusCode == 200
                    else {
                Task { @MainActor in completion([]) }
                return
            }

            do {
                let response = try JSONDecoder().decode(Response.self, from: data)

                var suggestions: [SearchSuggestion] = []
                for (index, result) in response.results.enumerated() {
                    let relevance = AutoCompleteScore.safari.rawValue - (index * 10)
                    suggestions.append(.init(
                        id: "google:\(result)",
                        title: result,
                        kind: .search,
                        score: relevance
                    ))
                }
                Task { @MainActor in completion(suggestions) }
                return
            } catch {
                Task { @MainActor in completion([]) }
                return
            }
        }.resume()
    }

    public override func resolve(
        _ input: String,
        tabs: [SearchTab],
        searchEngine: String,
        history: HistoryStore,
    ) -> AsyncStream<[SearchSuggestion]> {
        guard var components = URLComponents(string: urlString) else {
            return AsyncStream { continuation in
                continuation.yield([])
                continuation.finish()
            }
        }
        components.queryItems = [
            URLQueryItem(name: "json", value: "t"),
            URLQueryItem(name: "nolabels", value: "t"),
            URLQueryItem(name: "client", value: "iphonesafari"),
            URLQueryItem(name: "q", value: input)
        ]

        guard let url = components.url else {
            return AsyncStream { continuation in
                continuation.yield([])
                continuation.finish()
            }
        }

        return AsyncStream { continuation in
            let task = session.dataTask(with: url) { data, response, error in
                guard error == nil,
                      let data,
                      let response = response as? HTTPURLResponse,
                      response.statusCode == 200
                else {
                    continuation.yield([])
                    continuation.finish()
                    return
                }

                do {
                    let response = try JSONDecoder().decode(Response.self, from: data)

                    var suggestions: [SearchSuggestion] = []
                    for (index, result) in response.results.enumerated() {
                        let relevance = AutoCompleteScore.safari.rawValue - (index * 10)
                        suggestions.append(.init(
                            id: "google:\(result)",
                            title: result,
                            kind: .search,
                            score: relevance
                        ))
                    }
                    continuation.yield(suggestions)
                    continuation.finish()
                } catch {
                    continuation.yield([])
                    continuation.finish()
                    return
                }
            }

            continuation.onTermination = { @Sendable _ in
                task.cancel()
            }

            task.resume()
        }
    }
}
