//
//  FaviconService.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import SwiftUI
import FaviconFinder

#if os(iOS)
typealias FaviconImage = UIImage
#elseif os(macOS)
typealias FaviconImage = NSImage
#endif

#if os(iOS)
private extension Color {
    func isDark() -> Bool {
        let color = UIColor(self)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        guard color.getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return false }
        return 0.2126 * red + 0.7152 * green + 0.0722 * blue <= 0.6
    }
}
#endif

@MainActor
@Observable
final class FaviconService {
    
    var favicons: [String: FaviconImage] = [:]

    private var inFlight: Set<String> = []
    private var failedKeys: Set<String> = []

    private var savedThemedIcons: [String: Data] = [:]
    private let themedCacheURL: URL?

    init() {
        themedCacheURL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
            .first?.appendingPathComponent("ComfyPortal-ThemedFavicons.plist")
        if let themedCacheURL,
           let data = try? Data(contentsOf: themedCacheURL),
           let saved = try? PropertyListDecoder().decode([String: Data].self, from: data) {
            savedThemedIcons = saved
        }
    }

    private static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    func favicon(
        for pageURL: URL?, declaredAt faviconURL: URL?,
        backgroundColor: Color? = nil,
        useColorOnTabIcon: Bool = false,
        lightFaviconURL: URL? = nil,
        darkFaviconURL: URL? = nil
    ) -> FaviconImage? {
        if useColorOnTabIcon, let backgroundColor {
            // The dark variant is artwork intended to contrast with a dark surface.
            let isDark = backgroundColor.isDark()
            let savedKey = normalizedDomain(from: pageURL).map {
                "\($0):\(isDark ? "dark" : "light")"
            }
            let preferredURL = isDark ? darkFaviconURL : lightFaviconURL
            if let preferredURL {
                let themeKey = "themed:\(preferredURL.absoluteString)"
                if let cached = favicons[themeKey] { return cached }
                if !failedKeys.contains(themeKey) {
                    fetchThemed(key: themeKey, url: preferredURL, pageURL: pageURL, savedKey: savedKey)
                }
            }
            // Restore the last matching artwork before the page discovers its icon URLs.
            if let savedKey, let data = savedThemedIcons[savedKey] {
                let memoryKey = "saved-themed:\(savedKey)"
                if let cached = favicons[memoryKey] { return cached }
                if let image = FaviconImage(data: data) {
                    favicons[memoryKey] = image
                    return image
                }
            }
        }

        // Fast-path: check cache by declared URL first
        if let faviconURL, let cached = favicons[faviconURL.absoluteString] {
            return cached
        }

        // Fast-path: check cache by domain so other tabs/routes on same site don't flash or re-fetch
        if let domainKey = normalizedDomain(from: pageURL), let cached = favicons[domainKey] {
            return cached
        }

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

    private func fetchThemed(key: String, url: URL, pageURL: URL?, savedKey: String?) {
        guard !inFlight.contains(key) else { return }
        inFlight.insert(key)

        Task {
            defer { inFlight.remove(key) }
            do {
                let image = try await fetchImage(from: url, referer: pageURL)
                favicons[key] = image
                if let savedKey {
                    #if os(macOS)
                    let data = image.tiffRepresentation
                    #else
                    let data = image.pngData()
                    #endif
                    if let data {
                        savedThemedIcons[savedKey] = data
                        favicons["saved-themed:\(savedKey)"] = image
                        if let themedCacheURL,
                           let encoded = try? PropertyListEncoder().encode(savedThemedIcons) {
                            try? encoded.write(to: themedCacheURL, options: .atomic)
                        }
                    }
                }
            } catch {
                failedKeys.insert(key)
            }
        }
    }

    private func fetch(key: String, pageURL: URL?, faviconURL: URL?) {
        guard !inFlight.contains(key) else { return }

        inFlight.insert(key)

        Task {
            defer { inFlight.remove(key) }

            do {
                let image = try await loadImage(pageURL: pageURL, faviconURL: faviconURL)

                favicons[key] = image
                if let domainKey = normalizedDomain(from: pageURL) {
                    favicons[domainKey] = image
                }
                if let faviconURL {
                    favicons[faviconURL.absoluteString] = image
                }
            } catch {
                failedKeys.insert(key)
            }
        }
    }

    private func loadImage(pageURL: URL?, faviconURL: URL?) async throws -> FaviconImage {
        // 1. Try declared favicon URL if discovered from the page
        if let faviconURL {
            if let image = try? await fetchImage(from: faviconURL, referer: pageURL) {
                return image
            }
        }

        // 2. Try common favicon endpoints directly on the host
        if let pageURL, let host = pageURL.host {
            let scheme = pageURL.scheme ?? "https"
            let directCandidates = [
                "\(scheme)://\(host)/favicon.ico",
                "\(scheme)://\(host)/apple-touch-icon.png",
                "\(scheme)://\(host)/favicon.png"
            ].compactMap { URL(string: $0) }

            for candidate in directCandidates where candidate != faviconURL {
                if let image = try? await fetchImage(from: candidate, referer: pageURL) {
                    return image
                }
            }
        }

        // 3. Try FaviconFinder
        if let pageURL {
            if let finderImage = try? await fetchViaFaviconFinder(for: pageURL) {
                return finderImage
            }
        }

        // 4. Reliable CDN fallback (bypasses Cloudflare anti-bot blocks on domain root/ico)
        if let host = pageURL?.host ?? faviconURL?.host {
            let normalizedHost = host.lowercased().hasPrefix("www.") ? String(host.dropFirst(4)) : host
            if let googleURL = URL(string: "https://www.google.com/s2/favicons?domain=\(normalizedHost)&sz=64"),
               let image = try? await fetchImage(from: googleURL, referer: nil) {
                return image
            }
            if let ddgURL = URL(string: "https://icons.duckduckgo.com/ip3/\(normalizedHost).ico"),
               let image = try? await fetchImage(from: ddgURL, referer: nil) {
                return image
            }
        }

        throw URLError(.cannotDecodeContentData)
    }

    private func fetchImage(from url: URL, referer: URL?) async throws -> FaviconImage {
        var urlRequest = URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 8)
        urlRequest.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        if let referer {
            urlRequest.setValue(referer.absoluteString, forHTTPHeaderField: "Referer")
        }

        let (data, response) = try await URLSession.shared.data(for: urlRequest)
        if let httpResponse = response as? HTTPURLResponse,
           !(200..<300).contains(httpResponse.statusCode) {
            throw URLError(.badServerResponse)
        }
        guard let image = FaviconImage(data: data), !Self.isImageBlank(image) else {
            throw URLError(.cannotDecodeContentData)
        }
        return image
    }

    private func fetchViaFaviconFinder(for pageURL: URL) async throws -> FaviconImage {
        let favicon = try await FaviconFinder(url: pageURL)
            .fetchFaviconURLs()
            .download()
            .largest()

        guard let image = favicon.image?.image, !Self.isImageBlank(image) else {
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

    #if os(macOS)
    private static func isImageBlank(_ image: NSImage) -> Bool {
        guard image.size.width > 0, image.size.height > 0 else { return true }
        let rect = NSRect(origin: .zero, size: CGSize(width: 16, height: 16))
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 16,
            pixelsHigh: 16,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return false }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        image.draw(in: rect)
        NSGraphicsContext.restoreGraphicsState()

        for y in 0..<16 {
            for x in 0..<16 {
                if let color = bitmap.colorAt(x: x, y: y), color.alphaComponent > 0.05 {
                    return false
                }
            }
        }
        return true
    }
    #elseif os(iOS)
    private static func isImageBlank(_ image: UIImage) -> Bool {
        guard image.size.width > 0, image.size.height > 0 else { return true }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 16), format: format)
        let pngData = renderer.pngData { _ in
            image.draw(in: CGRect(x: 0, y: 0, width: 16, height: 16))
        }
        guard let testImage = UIImage(data: pngData),
              let cgImage = testImage.cgImage,
              let dataProvider = cgImage.dataProvider,
              let data = dataProvider.data,
              let ptr = CFDataGetBytePtr(data) else {
            return false
        }
        let length = CFDataGetLength(data)
        for i in stride(from: 3, to: length, by: 4) {
            if ptr[i] > 12 {
                return false
            }
        }
        return true
    }
    #endif
}
