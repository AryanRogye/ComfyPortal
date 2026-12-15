//
//  CopyToClipboardView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/14/26.
//

import SwiftUI

struct CopyToClipboardView: View {
    let result: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title)
                .foregroundStyle(.mint)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Copied to clipboard")
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.85))
                Text(result)
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 13)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(red: 0.10, green: 0.12, blue: 0.15))
                .strokeBorder(.mint.opacity(0.65))
                .shadow(color: .black.opacity(0.32), radius: 12, y: 6)
        }
        .accessibilityElement(children: .combine)
        .padding(20)
        .allowsHitTesting(false)
    }
}
