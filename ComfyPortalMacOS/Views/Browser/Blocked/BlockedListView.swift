//
//  BlockedListView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/12/26.
//

import SwiftUI

struct BlockedListView: View {

    @Environment(BlockStatsStore.self) private var blockStatsStore
    @Environment(FaviconService.self) private var faviconService

    @State private var showClearList = false

    private var sortedDomains: [(key: String, value: Int)] {
        blockStatsStore.urlInfo.sorted {
            $0.value > $1.value
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    summaryCard

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Blocked Domains")
                                .font(.headline)

                            Spacer()

                            Text("\(blockStatsStore.urlInfo.count) domains")
                                .foregroundStyle(.secondary)
                        }

                        if sortedDomains.isEmpty {
                            ContentUnavailableView(
                                "No Blocked Requests",
                                systemImage: "shield.checkered",
                                description: Text(
                                    "Blocked requests will appear here."
                                )
                            )
                        } else {
                            domainList
                        }
                    }
                }
                .padding(20)
            }
        }
        .frame(minWidth: 480, minHeight: 400)
        .navigationTitle("Content Blocking")
        .toolbar {
            ToolbarItem {
                Button("Clear History", systemImage: "trash") {
                    showClearList = true
                }
                .disabled(blockStatsStore.blockedUrls.isEmpty)
            }
        }
        .confirmationDialog(
            "Clear Blocking History?",
            isPresented: $showClearList
        ) {
            Button("Clear History", role: .destructive) {
                blockStatsStore.clearList()
            }
        } message: {
            Text("All recorded blocked requests will be removed.")
        }
    }

    private var summaryCard: some View {
        VStack(spacing: 8) {
            Text(blockStatsStore.blockedUrls.count, format: .number)
                .font(.system(size: 42, weight: .bold, design: .rounded))
                .contentTransition(.numericText())

            Text("Requests Blocked")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 16))
    }

    private var domainList: some View {
        LazyVStack(spacing: 0) {
            ForEach(sortedDomains, id: \.key) { item in
                HStack(spacing: 12) {

                    if let url = URL(string: "https://\(item.key)"),
                       let favicon = faviconService.favicon(for: url, declaredAt: nil) {
                        Image(nsImage: favicon)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 18, height: 18)
                    } else {
                        Image(systemName: "globe")
                            .foregroundStyle(.secondary)
                            .frame(width: 18, height: 18)
                    }

                    Text(item.key)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(item.key)

                    Spacer()

                    Text(item.value, format: .number)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 10)

                Divider()
            }
        }
    }
}
