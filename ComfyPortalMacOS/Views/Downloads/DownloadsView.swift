//
//  DownloadsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/18/26.
//

import SwiftUI
import AppKit

struct DownloadsView: View {

    @Bindable var webDownloadManager: WebDownloadManager

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {

            HStack {
                Text("Downloads")
                    .font(.headline)

                Spacer()

                Text("\(webDownloadManager.sessionDownloads.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()

            Divider()

            if webDownloadManager.sessionDownloads.isEmpty {
                ContentUnavailableView {
                    Label("No Downloads", systemImage: "arrow.down.circle")
                } description: {
                    Text("Your downloaded files will appear here.")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, 35)
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(
                            webDownloadManager.sessionDownloads.reversed(),
                            id: \.self
                        ) { url in
                            downloadRow(url)
                        }
                    }
                    .padding(8)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    private func downloadRow(_ url: URL) -> some View {
        Button {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } label: {
            HStack(spacing: 12) {

                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
                    .frame(width: 32, height: 32)

                VStack(alignment: .leading, spacing: 4) {
                    Text(url.lastPathComponent)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)

                    Text(url.deletingLastPathComponent().lastPathComponent)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                Image(systemName: "arrow.up.forward")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            .padding(8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
