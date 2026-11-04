//
//  HeaderImageInfo.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/24/26.
//

import SwiftUI

struct HeaderImageInfo: View {
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                appImage
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center) {
                    Text("ComfyPortal")
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    Button {
                        if let url = URL(string: "https://github.com/AryanRogye/ComfyPortalPublic") {
                            NSWorkspace.shared.open(
                                [url],
                                withApplicationAt: Bundle.main.bundleURL,
                                configuration: NSWorkspace.OpenConfiguration()
                            )
                        }
                    } label: {
                        Label("View on GitHub", systemImage: "link")
                    }
                    .buttonStyle(.link)
                    .font(.system(size: 13, weight: .medium))
                    .padding(.leading)
                }

                Text("Fast, lightweight web browser for macOS focused on simplicity, performance, and a clean browsing experience.")
                    .minimumScaleFactor(0.5)
                    .lineLimit(3)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity)
    }

    // MARK: - App Icon
    private var appImage: some View {
        Image(nsImage: NSApp.applicationIconImage)
            .resizable()
            .frame(width: 64, height: 64)
            .cornerRadius(12)
    }
}
