//
//  AllExtensionsPopover.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/22/26.
//

import SwiftUI

struct AllExtensionsPopover: View {

    @Environment(\.dismiss) private var dismiss
    let target: WebViewModel
    let height: CGFloat

    var totalHeight: CGFloat {
        CGFloat(min(max(50 * extensions.count, 1), 200))
    }

    @State private var extensions: [SafariExtension] = []

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(extensions, id: \.id) { safariExtension in
                    Button {
                        guard let webView = target.webView else { return }
                        let host = WebExtensionHostStore.shared.host(for: target.profile)
                        dismiss()
                        host.activate(webView)
                        host.performAction(for: safariExtension.bundleIdentifier)
                    } label: {
                        HoverBackground(cornerRadius: 11, innerColor: .black.opacity(0.1)) {
                            HStack {
                                SearchImageView(
                                    nsImage: safariExtension.image,
                                    size: height
                                )

                                Text(safariExtension.appName)
                                    .font(.body)
                                    .fontWeight(.medium)
                                    .minimumScaleFactor(0.5)
                                    .lineLimit(1)

                                Spacer()
                            }
                            .padding(.horizontal, 8)
                            .frame(width: 150, height: 50)
                            .contentShape(Rectangle())
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(width: 150)
        }
        .frame(width: 150, height: totalHeight, alignment: .top)
        .padding(8)
        .task(id: target.profile.id) {
            self.extensions = await WebExtensionDiscovery.installedExtensions(for: target.profile.name)
        }
    }
}

private struct SearchImageView: View {
    let nsImage: NSImage
    let size: CGFloat

    var body: some View {
        HoverBackground(innerColor: .black.opacity(0.1)) {
            Image(nsImage: nsImage)
                .resizable()
                .frame(width: size - 10, height: size - 10)
                .contentShape(Rectangle())
        }
    }
}
