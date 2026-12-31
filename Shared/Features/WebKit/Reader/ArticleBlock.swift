//
//  ArticleBlock.swift
//  Tuck
//
//  Created by Aryan Rogye on 12/13/26.
//

import SwiftUI

/// What `tuckReader()` in visibility.js returns.
struct ReaderPage: Decodable {
    let title: String?
    let byline: String?
    let blocks: [ArticleBlock]
}

enum ArticleBlock: Hashable {
    case paragraph(AttributedString)
    case heading(AttributedString, level: Int)
    case image(URL)
    case code(String)
    case quote(AttributedString)
    /// Rows from top to bottom, each with its cells from left to right
    case table([[ArticleTableCell]])
}

/// One box in a table.
struct ArticleTableCell: Hashable {
    let text: AttributedString
    let isHeader: Bool
    /// How many columns wide it is. Usually 1, more for titles that stretch across.
    let span: Int
}

extension ArticleBlock: Decodable {
    private enum CodingKeys: String, CodingKey { case type, runs, level, url, text, rows }

    /// One styled piece of text: `<a><strong>hi</strong></a>` -> { text: "hi", bold: true, link: "..." }
    private struct Run: Decodable {
        let text: String
        var bold: Bool?
        var italic: Bool?
        var code: Bool?
        var link: URL?
        /// Small text above the line, like the 9 in 10^9
        var raised: Bool?
        /// Small text below the line, like the 2 in H2O
        var lowered: Bool?
    }

    /// A table cell the way reader.js sends it
    private struct Cell: Decodable {
        let runs: [Run]
        let header: Bool
        let span: Int
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        switch try c.decode(String.self, forKey: .type) {
        case "heading":
            self = .heading(try Self.text(c), level: try c.decodeIfPresent(Int.self, forKey: .level) ?? 2)
        case "image":
            self = .image(try c.decode(URL.self, forKey: .url))
        case "code":
            self = .code(try c.decode(String.self, forKey: .text))
        case "quote":
            self = .quote(try Self.text(c))
        case "table":
            let rows = try c.decode([[Cell]].self, forKey: .rows)
            self = .table(rows.map { row in
                row.map { ArticleTableCell(text: Self.text($0.runs), isHeader: $0.header, span: $0.span) }
            })
        default:
            self = .paragraph(try Self.text(c))
        }
    }

    private static func text(_ c: KeyedDecodingContainer<CodingKeys>) throws -> AttributedString {
        text(try c.decodeIfPresent([Run].self, forKey: .runs) ?? [])
    }

    /// Glues the styled pieces together into one text
    private static func text(_ runs: [Run]) -> AttributedString {
        runs.reduce(into: AttributedString()) { result, run in
            var piece = AttributedString(run.text)
            var intent: InlinePresentationIntent = []
            if run.bold == true { intent.insert(.stronglyEmphasized) }
            if run.italic == true { intent.insert(.emphasized) }
            if run.code == true { intent.insert(.code) }
            if !intent.isEmpty { piece.inlinePresentationIntent = intent }
            piece.link = run.link
            // ReaderView also makes these smaller, since only it knows the text size
            if run.raised == true { piece.swiftUI.baselineOffset = 6 }
            if run.lowered == true { piece.swiftUI.baselineOffset = -3 }
            result += piece
        }
    }
}
