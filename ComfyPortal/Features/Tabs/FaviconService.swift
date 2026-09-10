//
//  FaviconService.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import SwiftUI
import FaviconFinder

@MainActor
@Observable
final class FaviconService {
    
    var favicons: [String: UIImage] = [:]

    private var inFlight: Set<String> = []
    private var failedKeys: Set<String> = []
    
    func favicon(for pageURL: URL?, declaredAt faviconURL: URL?) -> UIImage? {
        guard let key = cacheKey(for: pageURL, faviconURL: faviconURL) else {
            return nil
        }

        if let cached = favicons[key] {
            return cached
        }
        if failedKeys.contains(key) {
            return nil
        }

        fetch(key: key, pageURL: pageURL, faviconURL: faviconURL)
        return nil
    }
    
    private func fetch(key: String, pageURL: URL?, faviconURL: URL?) {
        guard !inFlight.contains(key) else { return }

        inFlight.insert(key)

        Task {
            defer { inFlight.remove(key) }

            do {
                let image = try await loadImage(pageURL: pageURL, faviconURL: faviconURL)

                favicons[key] = image
            } catch {
                failedKeys.insert(key)
            }
        }
    }

    private func loadImage(pageURL: URL?, faviconURL: URL?) async throws -> UIImage {
        if let faviconURL {
            var urlRequest = URLRequest(url: faviconURL)
            if let pageURL {
                urlRequest.setValue(pageURL.absoluteString, forHTTPHeaderField: "Referer")
            }

            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            if let response = response as? HTTPURLResponse,
               !(200..<300).contains(response.statusCode) {
                throw URLError(.badServerResponse)
            }
            guard let image = UIImage(data: data) else {
                throw URLError(.cannotDecodeContentData)
            }
            return image
        }

        guard let pageURL else {
            throw URLError(.badURL)
        }

        let favicon = try await FaviconFinder(url: pageURL)
            .fetchFaviconURLs()
            .download()
            .largest()

        guard let image = favicon.image?.image else {
            throw URLError(.cannotDecodeContentData)
        }
        return image
    }

    private func cacheKey(for pageURL: URL?, faviconURL: URL?) -> String? {
        if let faviconURL {
            return faviconURL.absoluteString
        }

        return normalizedDomain(from: pageURL)
    }

    private func normalizedDomain(from url: URL?) -> String? {
        guard let host = url?.host else { return nil }
        
        let lower = host.lowercased()
        
        if lower.hasPrefix("www.") {
            return String(lower.dropFirst(4))
        }
        
        return lower
    }
}
