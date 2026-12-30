//
//  ReaderAvailabilityTests.swift
//  ComfyPortal
//

import Testing
import WebKit
@testable import ComfyPortal

/// Loads small made-up pages and checks what readerAvailability.js says about them.
@Suite(.serialized)
@MainActor
struct ReaderAvailabilityTests {
    private let paragraph = "<p>" + String(repeating: "This is a normal sentence in a long article. ", count: 12) + "</p>"

    /// Lays out the page in a real web view, because the script measures sizes on screen.
    private func isReaderAvailable(_ body: String, scrolledTo y: Int = 0) async throws -> Bool {
        let url = try #require(Bundle.main.url(forResource: "readerAvailability", withExtension: "js"))
        let script = try String(contentsOf: url, encoding: .utf8)
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 1200, height: 700))

        webView.loadHTMLString("<!DOCTYPE html><html><body>\(body)</body></html>", baseURL: URL(string: "https://example.com/post"))
        for _ in 0..<200 where webView.isLoading {
            try await Task.sleep(for: .milliseconds(25))
        }
        try #require(!webView.isLoading)

        let result = try await webView.callAsyncJavaScript(
            script + "\nwindow.scrollTo(0, y); return window.comfyIsReaderAvailable()",
            arguments: ["y": y],
            in: nil,
            contentWorld: .page
        )
        return try #require(result as? Bool)
    }

    @Test
    func longArticleIsAvailable() async throws {
        let article = "<div><h1>Title</h1>" + String(repeating: paragraph, count: 20) + "</div>"
        #expect(try await isReaderAvailable(article))
    }

    @Test
    func longArticleIsStillAvailableAfterScrolling() async throws {
        let article = "<div><h1>Title</h1>" + String(repeating: paragraph, count: 60) + "</div>"
        #expect(try await isReaderAvailable(article, scrolledTo: 2000))
    }

    @Test
    func shortPageIsNotAvailable() async throws {
        #expect(try await !isReaderAvailable("<h1>Sign in</h1><p>Welcome back.</p>"))
    }

    @Test
    func listOfLinksIsNotAvailable() async throws {
        let links = (0..<100).map { "<li><a href='/story/\($0)'>A headline that links to story \($0)</a></li>" }.joined()
        #expect(try await !isReaderAvailable("<ul>\(links)</ul>"))
    }

    @Test
    func feedOfSimilarPostsIsNotAvailable() async throws {
        let post = "<div class='entry'>" + String(repeating: paragraph, count: 5) + "<div class='entry-footer'>Posted today</div></div>"
        #expect(try await !isReaderAvailable(String(repeating: post, count: 6)))
    }
}
