//
//  SidebarSectionHeader.swift
//  HuluPortal
//

import SwiftUI

struct SidebarSectionHeader: View {

    let title: LocalizedStringKey
    let systemImage: String
    let count: Int

    var body: some View {
        HStack(spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.footnote)
                .bold()
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: 8)

            Text(count, format: .number)
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(.quaternary, in: Capsule())
                .accessibilityLabel("\(count) tabs")
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
    }
}
