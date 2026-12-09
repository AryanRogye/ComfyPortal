//
//  OnboardingPageLayout.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/8/26.
//

import SwiftUI

/// Two-column page: the orb and copy on the left, a live demo on the right.
///
/// Example:
/// ```swift
/// OnboardingPageLayout(step: .search, eyebrow: "Search", title: "Pick your search engine", message: "...") {
///     SearchDemo()
/// }
/// ```
struct OnboardingPageLayout<Demo: View>: View {
    let step: OnboardingStep
    let eyebrow: String
    let title: String
    let message: String
    @ViewBuilder var demo: Demo

    var body: some View {
        HStack(alignment: .center, spacing: 36) {
            VStack(alignment: .leading, spacing: 14) {
                OrbSlot(step: step, size: 92)
                    .padding(.leading, -10)
                    .padding(.bottom, 4)

                Text(eyebrow.uppercased())
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(.white.mix(with: .gray, by: 0.5))
                    .staggeredAppear(delay: 0.05)

                RevealText(
                    Text(title)
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.white),
                    delay: 0.1,
                    duration: 0.9
                )
                .fixedSize(horizontal: false, vertical: true)

                Text(message)
                    .font(.system(size: 14))
                    .foregroundStyle(.white.mix(with: .gray, by: 0.5))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .staggeredAppear(delay: 0.35)
            }
            .frame(width: 300, alignment: .leading)

            demo
                .frame(maxWidth: .infinity)
                .staggeredAppear(delay: 0.25)
        }
        .padding(.horizontal, 48)
        .padding(.top, 36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The frosted panel every demo sits on.
struct DemoPanel<Content: View>: View {
    var cornerRadius: CGFloat = 26
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(22)
            .frame(maxWidth: .infinity)
            .glassRect(cornerRadius: cornerRadius)
    }
}
