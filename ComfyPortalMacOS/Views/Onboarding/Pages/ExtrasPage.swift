//
//  ExtrasPage.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/8/26.
//


//
//  ExtrasPage.swift
//  ComfyPortalOnboardingUITest
//

import SwiftUI

/// The "there's more" page. The orb morphs into its spinning form
/// here, the same look it has while connected tools work in the background.
struct ExtrasPage: View {
    private let features: [ExtraFeature] = [
        ExtraFeature(
            symbol: "puzzlepiece.extension.fill",
            tint: Color(red: 0.36, green: 0.55, blue: 0.98),
            title: "Extensions",
            detail: "Run Safari Web Extensions like uBlock Origin Lite and Bitwarden.",
            where: "Settings → Extensions"
        ),
        ExtraFeature(
            symbol: "note.text",
            tint: Color(red: 0.98, green: 0.74, blue: 0.28),
            title: "Notes",
            detail: "Jot things down without leaving the page. Vim mode included.",
            where: "Side panel"
        )
    ]

    var body: some View {
        OnboardingPageLayout(
            step: .extras,
            eyebrow: "And More",
            title: "Little things, done well",
            message: "A few more things worth knowing about. That spinning orb is what you'll see when connected tools are busy in a background tab."
        ) {
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    FeatureTile(feature: features[0]).staggeredAppear(delay: 0.35)
                    FeatureTile(feature: features[1]).staggeredAppear(delay: 0.45)
                }
            }
            // Size to the tiles instead of stretching to the page height.
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct ExtraFeature: Identifiable {
    let symbol: String
    let tint: Color
    let title: String
    let detail: String
    let `where`: String

    var id: String { title }
}

/// A glass card that lifts and wiggles its icon on hover.
private struct FeatureTile: View {
    let feature: ExtraFeature
    @State private var isHovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: feature.symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(feature.tint.gradient, in: .rect(cornerRadius: 10))
                .shadow(color: feature.tint.opacity(0.45), radius: isHovering ? 10 : 4, y: 2)
                .symbolEffect(.wiggle, value: isHovering)

            Text(feature.title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))

            Text(feature.detail)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)

            Text(feature.where)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(feature.tint)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 168, alignment: .topLeading)
        .glassRect(cornerRadius: 20)
        .scaleEffect(isHovering ? 1.025 : 1)
        .onHover { hovering in
            withAnimation(.spring(duration: 0.35, bounce: 0.3)) { isHovering = hovering }
        }
    }
}
