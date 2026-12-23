//
//  AllExtensionsPopover.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/22/26.
//

import SwiftUI

struct AllExtensionsPopover: View {

    let height: CGFloat

    @Bindable private var extensionStore = WebExtensionStore.shared

    var totalHeight: CGFloat {
        CGFloat(min(50 * extensionStore.extensions.count, 200))
    }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(extensionStore.extensions, id: \.id) { safariExtension in
                    Button {
                        WebExtensionHost.shared.performAction(
                            for: safariExtension.bundleIdentifier
                        )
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
