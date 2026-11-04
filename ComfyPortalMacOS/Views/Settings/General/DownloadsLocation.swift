//
//  DownloadsLocation.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI
import UniformTypeIdentifiers

struct DownloadsLocation: View {

    @Environment(WebDownloadManager.self) var downloader
    @State private var pickLocation = false

    @State private var error: String?
    @State private var showError: Bool = false

    var body: some View {
        GeneralSettingsOption(header: "Downloads") {
            if let downloadLocation = downloader.downloadURL {
                HStack {
                    Image(systemName: "folder")
                        .font(.system(size: 22))
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(downloadLocation.lastPathComponent)
                            .font(.system(size: 13, weight: .medium))

                        Text(downloadLocation.path())
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(downloadLocation.path())
                    }

                    Spacer()

                    Button("Open") {
                        NSWorkspace.shared.open(downloadLocation)
                    }
                    Button("Change...") {
                        pickLocation = true
                    }

                }
            }
        }
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
        .fileImporter(
            isPresented: $pickLocation,
            allowedContentTypes: [.folder]) { result in
                switch result {
                case .success(let success):
                    downloader.storeURL(success)
                case .failure(let failure):
                    self.error = failure.localizedDescription
                    self.showError = true
                }
            }

    }
}
