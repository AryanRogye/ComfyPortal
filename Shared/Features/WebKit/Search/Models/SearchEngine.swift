//
//  SearchEngine.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/9/26.
//

import Foundation
import Defaults
import SwiftUI

enum SearchEngine: String, CaseIterable, Defaults.Serializable {
    case google = "Google"
    case duckDuckGo = "DuckDuckGo"
    case braveSearch = "Brave Search"
    case yandex = "Yandex"

    /// The landing page used when a new tab is opened or the home action is selected.
    var homeURL: URL {
        switch self {
        case .google:
            URL(string: "https://www.google.com")!
        case .duckDuckGo:
            URL(string: "https://duckduckgo.com")!
        case .braveSearch:
            URL(string: "https://search.brave.com")!
        case .yandex:
            URL(string: "https://yandex.com/")!
        }
    }

    /// Generates a search URL using the currently selected search engine.
    ///
    /// Examples:
    ///
    /// Google:
    /// Input:
    ///     "comfy browser"
    /// Output:
    ///     https://www.google.com/search?q=comfy%20browser
    ///
    /// DuckDuckGo:
    /// Input:
    ///     "comfy browser"
    /// Output:
    ///     https://duckduckgo.com/?q=comfy%20browser
    ///
    /// Brave Search:
    /// Input:
    ///     "comfy browser"
    /// Output:
    ///     https://search.brave.com/search?q=comfy%20browser
    ///
    /// Yandex:
    /// Input:
    ///     "comfy browser"
    /// Output:
    ///     https://yandex.com/search/text=comfy%20browser
    ///
    /// - Parameter query: The raw search query entered by the user.
    /// - Returns: A fully encoded search URL for the selected search engine.
    func search(
        for query: String
    ) -> URL? {
        var components = URLComponents()
        components.scheme = "https"

        switch self {
        case .google:
            components.host = "www.google.com"
            components.path = "/search"
        case .duckDuckGo:
            components.host = "duckduckgo.com"
            components.path = "/"
        case .braveSearch:
            components.host = "search.brave.com"
            components.path = "/search"
        case .yandex:
            components.host = "yandex.com"
            components.path = "/search/"
        }

        switch self {
        case .yandex:
            components.queryItems = [URLQueryItem(name: "text", value: query)]
        default:
            components.queryItems = [URLQueryItem(name: "q", value: query)]
        }
        return components.url
    }

    var symbolName: String {
        switch self {
        case .google: "magnifyingglass"
        case .duckDuckGo: "bird.fill"
        case .braveSearch: "shield.lefthalf.filled"
        case .yandex: "y.circle.fill"
        }
    }
}
