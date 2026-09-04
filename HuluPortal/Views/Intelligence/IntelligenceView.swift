//
//  IntelligenceView.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import SwiftUI


enum LabTool: String, CaseIterable, Identifiable {
    case snapshot = "Snapshot"
    case networkFiltering = "Network Filtering"
    case customHtml = "Custom Html"
    case console = "Console"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .snapshot: return "camera.viewfinder"
        case .networkFiltering: return "network.badge.shield.half.filled"
        case .customHtml: return "book.pages"
        case .console: return "terminal"
        }
    }
}

struct IntelligenceView: View {

    @ObservedObject var currentTab: WebViewModel
    @AppStorage("SelectedTool") private var selectedTool: LabTool = .snapshot

    @State private var consoleContent: [String] = []

    var body: some View {
        VStack(spacing: 0) {

            IntelligenceTabView(selectedTool: $selectedTool)

            Divider()

            // Selected tool's panel
            ScrollView {
                Group {
                    switch selectedTool {
                    case .snapshot:
                        SnapshotPanel(currentTab: currentTab)
                    case .networkFiltering:
                        NetworkFiltering(
                            currentTab: currentTab,
                            consoleContent: $consoleContent
                        )
                    case .customHtml:
                        CustomHtmlPage(
                            currentTab: currentTab,
                            consoleContent: $consoleContent
                        )
                    case .console:
                        ConsoleContent(consoleContent: $consoleContent)
                    }
                }
                .padding()
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 200)
    }
}

struct ConsoleContent: View {

    @Binding var consoleContent: [String]

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    if consoleContent.isEmpty {
                        Text("No output yet")
                            .font(.system(.footnote, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .padding(.top, 8)
                    }

                    ForEach(Array(consoleContent.enumerated()), id: \.offset) { index, line in
                        Text(line)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.green)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                            .id(index)
                    }
                }
                .padding(8)
            }
            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .onChange(of: consoleContent.count) { _, _ in
                guard let lastIndex = consoleContent.indices.last else { return }
                withAnimation {
                    proxy.scrollTo(lastIndex, anchor: .bottom)
                }
            }
            .overlay(alignment: .topTrailing) {
                if !consoleContent.isEmpty {
                    Button {
                        consoleContent.removeAll()
                    } label: {
                        Image(systemName: "trash")
                            .font(.caption)
                            .padding(6)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .padding(6)
                }
            }
        }
    }
}
