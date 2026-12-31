//
//  ReaderView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/29/26.
//

import SwiftUI

/// Shows an article as a clean page: one centered column, easy to read, no clutter.
/// It covers the web page, which stays loaded underneath.
struct ReaderView: View {

    let title: String?
    let byline: String?
    let blocks: [ArticleBlock]
    let onOpenLink: (URL) -> Void

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 22) {
                header

                ForEach(blocks.indices, id: \.self) { index in
                    ReaderBlockView(block: blocks[index])
                }
            }
            .frame(maxWidth: 680, alignment: .leading)
            .padding(.horizontal, 40)
            .padding(.vertical, 64)
            .frame(maxWidth: .infinity) // centers the column in the window
        }
        .background(Color(nsColor: .textBackgroundColor)) // white, or dark in dark mode
        .textSelection(.enabled)
        // Without this, links would open in the Mac's default browser
        .environment(\.openURL, OpenURLAction { url in
            onOpenLink(url)
            return .handled
        })
    }

    @ViewBuilder
    private var header: some View {
        if let title, !title.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(.system(size: 36, weight: .bold, design: .serif))
                    .lineSpacing(2)

                if let byline, !byline.isEmpty {
                    Text(byline)
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }

                Divider()
                    .padding(.top, 8)
            }
        }
    }
}

// MARK: - Reader Block
/// Draws one piece of the article, like a paragraph or an image.
private struct ReaderBlockView: View {
    let block: ArticleBlock

    var body: some View {
        switch block {
        case .paragraph(let text):
            Text(text.shrinkingRaisedText(size: 19, design: .serif))
                .font(.system(size: 19, design: .serif))
                .lineSpacing(8)

        case .heading(let text, let level):
            Text(text.shrinkingRaisedText(size: level <= 2 ? 27 : 22, weight: .bold, design: .serif))
                .font(.system(size: level <= 2 ? 27 : 22, weight: .bold, design: .serif))
                .padding(.top, 14) // keeps it closer to the text below than above

        case .quote(let text):
            Text(text.shrinkingRaisedText(size: 19, design: .serif))
                .font(.system(size: 19, design: .serif))
                .italic()
                .lineSpacing(8)
                .foregroundStyle(.secondary)
                .padding(.leading, 20)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(.quaternary)
                        .frame(width: 3)
                }

        case .code(let code):
            ScrollView(.horizontal) { // long lines scroll instead of wrapping
                Text(code)
                    .font(.system(size: 14, design: .monospaced))
                    .lineSpacing(4)
                    .padding(16)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))

        case .table(let rows):
            ReaderTableView(rows: rows)

        case .image(let url):
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    // Small images keep their size, big ones shrink to fit the column
                    ViewThatFits(in: .horizontal) {
                        image
                        image.resizable().scaledToFit()
                    }
                    .clipShape(.rect(cornerRadius: 10))
                } else if phase.error == nil {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(.quaternary.opacity(0.5))
                        .frame(height: 240)
                }
                // If the image can't load, show nothing
            }
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - Reader Table
/// Draws a table in a rounded box with a thin line between rows.
private struct ReaderTableView: View {
    let rows: [[ArticleTableCell]]

    private let wideColumnWidth: CGFloat = 150

    var body: some View {
        let columnCount = rows.map { row in row.reduce(0) { $0 + $1.span } }.max() ?? 1

        Group {
            if columnCount <= 4 {
                grid(columnWidth: nil)
            } else {
                // Too many columns to fit, so give each a set width and scroll sideways
                ScrollView(.horizontal) {
                    grid(columnWidth: wideColumnWidth)
                }
            }
        }
        .background(.quaternary.opacity(0.3), in: .rect(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .stroke(.quaternary)
        }
    }

    /// With no `columnWidth`, the columns share the space they have.
    private func grid(columnWidth: CGFloat?) -> some View {
        Grid(alignment: .topLeading, horizontalSpacing: 0, verticalSpacing: 0) {
            ForEach(rows.indices, id: \.self) { rowIndex in
                if rowIndex > 0 {
                    Divider()
                        .gridCellUnsizedAxes(.horizontal) // don't let the line stretch the table
                }

                GridRow {
                    ForEach(rows[rowIndex].indices, id: \.self) { cellIndex in
                        let cell = rows[rowIndex][cellIndex]

                        Text(cell.text.shrinkingRaisedText(size: 15, weight: cell.isHeader ? .semibold : .regular))
                            .font(.system(size: 15, weight: cell.isHeader ? .semibold : .regular))
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true) // never cut text off
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .frame(width: columnWidth.map { $0 * CGFloat(cell.span) }, alignment: .leading)
                            .frame(maxWidth: columnWidth == nil ? .infinity : nil, alignment: .leading)
                            .gridCellColumns(cell.span)
                    }
                }
            }
        }
    }
}

// MARK: - Raised and Lowered Text
private extension AttributedString {
    /// Makes the 9 in 10^9 and the 2 in H2O smaller than the text around them.
    /// Pass the same size, weight and design as the `Text` it goes in.
    func shrinkingRaisedText(
        size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default
    ) -> AttributedString {
        var result = self
        for run in runs where run.swiftUI.baselineOffset != nil {
            result[run.range].swiftUI.font = .system(size: size * 0.7, weight: weight, design: design)
        }
        return result
    }
}
