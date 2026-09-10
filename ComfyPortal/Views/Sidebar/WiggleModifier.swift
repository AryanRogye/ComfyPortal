//
//  WiggleModifier.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/6/26.
//

import SwiftUI

struct SubtleWiggleModifier: ViewModifier {
    let isReorderingEnabled: Bool
    let isWiggling: Bool
    // give each instance a unique phase so a list of icons doesn't wiggle in unison
    let phaseOffset: Double = Double.random(in: 0...0.3)

    func body(content: Content) -> some View {
        content
            .scaleEffect(isReorderingEnabled ? 1.04 : 1.0)
            .rotationEffect(
                .degrees(!isReorderingEnabled ? 0 : isWiggling ? -2.5 : 2.5)
            )
            .offset(
                y: !isReorderingEnabled ? 0 : isWiggling ? -1 : 1
            )
            .animation(
                isReorderingEnabled
                ? .easeInOut(duration: 0.14)
                    .repeatForever(autoreverses: true)
                    .delay(phaseOffset)
                : .default,
                value: isWiggling
            )
            .animation(.easeOut(duration: 0.15), value: isReorderingEnabled)
    }
}

struct WiggleModifier: ViewModifier {

    let isReorderingEnabled: Bool
    let isWiggling: Bool

    func body(content: Content) -> some View {
        content
            .rotationEffect(
                .degrees(!isReorderingEnabled ? 0 : isWiggling ? -5 : 5)
            )
            .offset(
                y: !isReorderingEnabled ? 0 : isWiggling ? -1 : 1
            )
            .animation(
                isReorderingEnabled
                ? .easeInOut(duration: 0.16).repeatForever(autoreverses: true)
                : .default,
                value: isWiggling
            )
    }
}
