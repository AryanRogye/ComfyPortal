//
//  ReaderScriptTests.swift
//  ComfyPortal
//

import Testing
import SwiftUI
import WebKit
@testable import ComfyPortal

/// Runs reader.js on small made-up articles and checks the blocks that come out.
@Suite(.serialized)
@MainActor
struct ReaderScriptTests {
    @Test
    func registersIdenticalScriptsOnceAndKeepsDifferentInjectionTimes() {
        let controller = WKUserContentController()
        for time in [WKUserScriptInjectionTime.atDocumentStart, .atDocumentStart, .atDocumentEnd] {
            controller.addUserScriptIfNeeded(WKUserScript(
                source: "window.test = true",
                injectionTime: time,
                forMainFrameOnly: true
            ))
        }
        #expect(controller.userScripts.count == 2)
    }

    private func readerBlocks(withBody body: String) async throws -> [ArticleBlock] {
        let url = try #require(Bundle.main.url(forResource: "reader", withExtension: "js"))
        let script = try String(contentsOf: url, encoding: .utf8)
        let paragraph = "<p>" + String(repeating: "This is a normal sentence, in a long article. ", count: 12) + "</p>"
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 1200, height: 700))

        webView.loadHTMLString(
            "<!DOCTYPE html><html><body><article>\(paragraph)\(paragraph)\(body)\(paragraph)</article></body></html>",
            baseURL: URL(string: "https://example.com/post")
        )
        for _ in 0..<200 where webView.isLoading {
            try await Task.sleep(for: .milliseconds(25))
        }

        let json = try #require(try await webView.evaluateJavaScript(script + "\ntuckReader()") as? String)
        return try JSONDecoder().decode(ReaderPage.self, from: Data(json.utf8)).blocks
    }

    private func tables(in blocks: [ArticleBlock]) -> [[[ArticleTableCell]]] {
        blocks.compactMap { if case .table(let rows) = $0 { rows } else { nil } }
    }

    @Test
    func keepsRowsHeadersAndWideCells() async throws {
        let blocks = try await readerBlocks(withBody: """
            <table>
                <tr><th colspan="2">General information</th></tr>
                <tr><th>Unit of</th><td><a href="/length">length</a></td></tr>
                <tr><th>Symbol</th><td>nm</td></tr>
            </table>
            """)
        let rows = try #require(tables(in: blocks).first)

        #expect(rows.map { $0.map { String($0.text.characters) } } == [["General information"], ["Unit of", "length"], ["Symbol", "nm"]])
        #expect(rows[0][0].span == 2)
        #expect(rows[1].map(\.isHeader) == [true, false])
    }

    @Test
    func tallCellsKeepColumnsLinedUp() async throws {
        let blocks = try await readerBlocks(withBody: """
            <table>
                <tr><th>Year</th><th>Name</th></tr>
                <tr><td rowspan="2">2026</td><td>First</td></tr>
                <tr><td>Second</td></tr>
            </table>
            """)
        let rows = try #require(tables(in: blocks).first)

        #expect(rows.last?.map { String($0.text.characters) } == ["", "Second"])
    }

    @Test
    func tableUsedForLayoutIsReadAsText() async throws {
        let longText = String(repeating: "Words, that belong to the article. ", count: 30)
        let blocks = try await readerBlocks(withBody: "<table><tr><td>Menu</td><td><p>\(longText)</p></td></tr><tr><td>A</td><td>B</td></tr></table>")

        #expect(tables(in: blocks).isEmpty)
    }

    @Test
    func raisedAndLoweredTextIsMarked() async throws {
        let blocks = try await readerBlocks(withBody: "<p>About 10<sup>9</sup> parts of H<sub>2</sub>O, more or less.</p>")
        let text = try #require(blocks.compactMap { block -> AttributedString? in
            if case .paragraph(let text) = block, String(text.characters).hasPrefix("About") { text } else { nil }
        }.first)
        let marked = text.runs.compactMap { run -> String? in
            guard let offset = run.swiftUI.baselineOffset else { return nil }
            return (offset > 0 ? "raised " : "lowered ") + String(text[run.range].characters)
        }

        #expect(marked == ["raised 9", "lowered 2"])
    }

    @Test
    func paragraphsInsideFontTagStaySeparate() async throws {
        let sentence = String(repeating: "Words, that belong to the article. ", count: 8)
        let blocks = try await readerBlocks(withBody: "<font>First. \(sentence)<br><br>Second. \(sentence)<br><br>Third. \(sentence)</font>")
        let starts = blocks.compactMap { block -> String? in
            guard case .paragraph(let text) = block else { return nil }
            return String(text.characters).components(separatedBy: " ").first
        }

        #expect(starts.filter { ["First.", "Second.", "Third."].contains($0) } == ["First.", "Second.", "Third."])
    }
}
