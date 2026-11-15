import AppKit
import SwiftUI
import Testing
@testable import ComfyPortal

/// Covers which favicon artwork is chosen for a tab.
///
/// The "dark" asset is artwork meant to sit on a dark surface (GitHub's white octocat),
/// and the "light" asset is meant for a light surface. The surface is the tab's background
/// color, not the system appearance, so a dark website in macOS light mode still wants the dark asset.
///
/// Every themed URL is pre-seeded in `favicons`, so these tests never touch the network.
@Suite(.serialized)
@MainActor
struct FaviconServiceTests {

    // MARK: - Fixtures

    private let pageURL = URL(string: "https://favicon-tests.example/home")!
    private let declaredURL = URL(string: "https://favicon-tests.example/favicon.ico")!
    private let lightURL = URL(string: "https://favicon-tests.example/favicon-light.png")!
    private let darkURL = URL(string: "https://favicon-tests.example/favicon-dark.png")!

    /// Images are reference types, so identity tells us which artwork came back.
    private let lightImage = NSImage(size: NSSize(width: 16, height: 16))
    private let darkImage = NSImage(size: NSSize(width: 16, height: 16))
    private let declaredImage = NSImage(size: NSSize(width: 16, height: 16))

    private static let githubDarkPage = Color(.sRGB, red: 1 / 255, green: 4 / 255, blue: 9 / 255)
    private static let whitePage = Color.white

    /// A service where light, dark and declared artwork are all already cached.
    private func makeService() -> FaviconService {
        let service = FaviconService()
        service.favicons["themed:\(lightURL.absoluteString)"] = lightImage
        service.favicons["themed:\(darkURL.absoluteString)"] = darkImage
        service.favicons[declaredURL.absoluteString] = declaredImage
        return service
    }

    private func favicon(
        from service: FaviconService,
        on background: Color?,
        useColorOnTabIcon: Bool = true,
        light: URL? = nil,
        dark: URL? = nil
    ) -> NSImage? {
        service.favicon(
            for: pageURL,
            declaredAt: declaredURL,
            backgroundColor: background,
            useColorOnTabIcon: useColorOnTabIcon,
            lightFaviconURL: light ?? lightURL,
            darkFaviconURL: dark ?? darkURL
        )
    }

    // MARK: - Picking the variant

    @Test func `Dark page uses the dark artwork`() {
        let service = makeService()
        #expect(favicon(from: service, on: Self.githubDarkPage) === darkImage)
    }

    @Test func `Light page uses the light artwork`() {
        let service = makeService()
        #expect(favicon(from: service, on: Self.whitePage) === lightImage)
    }

    /// The system appearance is irrelevant here. A dark site opened in macOS light mode
    /// still draws on a dark tab, so it needs the dark artwork.
    @Test func `Dark website in light mode still shows the dark artwork`() {
        let service = makeService()
        var image: NSImage?
        NSAppearance(named: .aqua)!.performAsCurrentDrawingAppearance {
            image = favicon(from: service, on: Self.githubDarkPage)
        }
        #expect(image === darkImage)
    }

    @Test func `Light website in dark mode still shows the light artwork`() {
        let service = makeService()
        var image: NSImage?
        NSAppearance(named: .darkAqua)!.performAsCurrentDrawingAppearance {
            image = favicon(from: service, on: Self.whitePage)
        }
        #expect(image === lightImage)
    }

    /// Regression: a tab created while a light page was active kept the stale light color.
    @Test func `Changing the page color from light to dark flips the artwork`() {
        let service = makeService()
        #expect(favicon(from: service, on: Self.whitePage) === lightImage)
        #expect(favicon(from: service, on: Self.githubDarkPage) === darkImage)
        #expect(favicon(from: service, on: Self.whitePage) === lightImage)
    }

    // MARK: - Missing or disabled theming

    @Test func `Dark page without a dark URL never falls back to the light artwork`() {
        let service = FaviconService()
        service.favicons["themed:\(lightURL.absoluteString)"] = lightImage
        service.favicons[declaredURL.absoluteString] = declaredImage

        let image = service.favicon(
            for: pageURL,
            declaredAt: declaredURL,
            backgroundColor: Self.githubDarkPage,
            useColorOnTabIcon: true,
            lightFaviconURL: lightURL,
            darkFaviconURL: nil
        )
        #expect(image === declaredImage)
    }

    @Test func `Light page without a light URL never falls back to the dark artwork`() {
        let service = FaviconService()
        service.favicons["themed:\(darkURL.absoluteString)"] = darkImage
        service.favicons[declaredURL.absoluteString] = declaredImage

        let image = service.favicon(
            for: pageURL,
            declaredAt: declaredURL,
            backgroundColor: Self.whitePage,
            useColorOnTabIcon: true,
            lightFaviconURL: nil,
            darkFaviconURL: darkURL
        )
        #expect(image === declaredImage)
    }

    @Test func `Themed artwork is ignored when color on tab icon is off`() {
        let service = makeService()
        #expect(favicon(from: service, on: Self.githubDarkPage, useColorOnTabIcon: false) === declaredImage)
        #expect(favicon(from: service, on: Self.whitePage, useColorOnTabIcon: false) === declaredImage)
    }

    @Test func `Themed artwork is ignored without a background color`() {
        let service = makeService()
        #expect(favicon(from: service, on: nil) === declaredImage)
    }

    @Test func `Site with no themed icons shows its declared icon on any page color`() {
        let service = FaviconService()
        service.favicons[declaredURL.absoluteString] = declaredImage

        for background in [Self.githubDarkPage, Self.whitePage] {
            let image = service.favicon(
                for: pageURL,
                declaredAt: declaredURL,
                backgroundColor: background,
                useColorOnTabIcon: true,
                lightFaviconURL: nil,
                darkFaviconURL: nil
            )
            #expect(image === declaredImage)
        }
    }
}

/// `Color.isDark()` is what decides the variant, so its boundaries matter.
@Suite
struct ColorIsDarkTests {

    @Test(arguments: [
        ("GitHub dark", Color(.sRGB, red: 1 / 255, green: 4 / 255, blue: 9 / 255)),
        ("GitHub dimmed", Color(.sRGB, red: 13 / 255, green: 17 / 255, blue: 23 / 255)),
        ("Black", Color.black),
        ("Pure blue", Color(.sRGB, red: 0, green: 0, blue: 1)),
        ("Just below threshold", Color(.sRGB, white: 0.59))
    ])
    func `Counts as dark`(name: String, color: Color) {
        #expect(color.isDark(), "\(name) should be dark")
    }

    @Test(arguments: [
        ("White", Color.white),
        ("Google Docs gray", Color(.sRGB, red: 249 / 255, green: 251 / 255, blue: 253 / 255)),
        ("Pure yellow", Color(.sRGB, red: 1, green: 1, blue: 0)),
        ("Pure green", Color(.sRGB, red: 0, green: 1, blue: 0)),
        ("Just above threshold", Color(.sRGB, white: 0.61))
    ])
    func `Counts as light`(name: String, color: Color) {
        #expect(!color.isDark(), "\(name) should be light")
    }
}
