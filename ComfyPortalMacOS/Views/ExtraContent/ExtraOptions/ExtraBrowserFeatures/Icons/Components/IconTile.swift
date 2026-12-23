//
//  IconTile.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/22/26.
//

import SwiftUI

/// An icon with its title. The whole tile is the hover area.
struct IconTile<Icon: View>: View {
    let title: String
    @ViewBuilder let icon: (Bool) -> Icon
    let action: () -> Void

    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            action()
        } label: {
            VStack(spacing: 12) {
                icon(isHovered && !reduceMotion)
                    .frame(width: 80, height: 64)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 110, height: 104)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
