//
//  OnboardingBackground.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/7/26.
//

import SwiftUI

/// Slowly drifting mesh gradient in the orb's colors.
/// Turns warm red while the private tab preview is on.
struct OnboardingBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isPrivate: Bool
    /// 0...1, nudges the glow from left to right as the steps advance.
    let progress: Double

    var body: some View {
        ZStack {
            baseColor

            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    MeshGradient(
                        width: 3,
                        height: 3,
                        points: meshPoints(time: time),
                        colors: meshColors,
                        smoothsColors: true
                    )
                    .opacity(colorScheme == .dark ? 0.55 : 0.45)
                    .blur(radius: 40)
//
                    // A soft spotlight behind wherever the content sits.
                    RadialGradient(
                        colors: [spotlightColor.opacity(colorScheme == .dark ? 0.22 : 0.35), .clear],
                        center: UnitPoint(x: 0.3 + progress * 0.4, y: 0.42),
                        startRadius: 10,
                        endRadius: 420
                    )
                    .blendMode(colorScheme == .dark ? .plusLighter : .normal)
                }
            }

            // Outside the timeline so the grain is drawn once, not every frame.
            FilmGrain()
                .opacity(colorScheme == .dark ? 0.05 : 0.035)
                .blendMode(.overlay)
        }
        .animation(.easeInOut(duration: 0.9), value: isPrivate)
        .animation(.easeInOut(duration: 0.9), value: progress)
        .ignoresSafeArea()
    }

    /// Main app window colors, from `Constants.Theme.windowBackground`
    /// and `privateWindowBackground`.
    private var baseColor: Color {
        switch (colorScheme == .dark, isPrivate) {
        /// DARK, NOT PRIVATE
        case (true, false): Color(hex: "#161616")!
        /// DARK, PRIVATEE
        case (true, true): Color(hex: "#291414")!
        /// LIGHT, NOT PRIVATE
        case (false, false): Color(hex: "#EDEDF0")!
        /// LIGHT, PRIVATE
        case (false, true): Color(hex: "#DED1D6")!
        }
    }

    private var spotlightColor: Color {
        isPrivate ? Color(red: 1.0, green: 0.45, blue: 0.45) : Color(red: 0.55, green: 0.75, blue: 0.98)
    }

    /// Colors come from `OrbPalette.comfyPortal` (rest + busy) so the
    /// background always feels like it belongs to the orb.
    private var meshColors: [Color] {
        if isPrivate {
            return [
                Color(hex: "#9E0F14")!, Color(hex: "#660D1A")!, Color(hex: "#F2383D")!,
                Color(hex: "#4C0A14")!, Color(hex: "#FF8C80")!, Color(hex: "#990D1A")!,
                Color(hex: "#FFBFCC")!, Color(hex: "#9E0F14")!, Color(hex: "#59080F")!,
            ]
        }
        return [
            Color(hex: "#122B4D")!, Color(hex: "#123D62")!, Color(hex: "#326D99")!,
            Color(hex: "#145C50")!, Color(hex: "#245C78")!, Color(hex: "#142E50")!,
            Color(hex: "#123D36")!, Color(hex: "#183B60")!, Color(hex: "#27816B")!,
        ]
    }

    /// Corners stay pinned, the edges and middle wander a little.
    private func meshPoints(time: TimeInterval) -> [SIMD2<Float>] {
        let t = Float(time)
        func wobble(_ speed: Float, _ phase: Float, _ amount: Float = 0.08) -> Float {
            sin(t * speed + phase) * amount
        }
        return [
            [0, 0], [0.5 + wobble(0.31, 0), 0], [1, 0],
            [0, 0.5 + wobble(0.27, 1)], [0.5 + wobble(0.23, 2, 0.14), 0.5 + wobble(0.29, 3, 0.14)], [1, 0.5 + wobble(0.33, 4)],
            [0, 1], [0.5 + wobble(0.25, 5), 1], [1, 1],
        ]
    }
}

/// A static speckle layer so the gradient does not band on large displays.
private struct FilmGrain: View {
    var body: some View {
        Canvas { context, size in
            var generator = SplitMix64(seed: 7)
            let dotCount = Int(size.width * size.height / 90)
            for _ in 0..<dotCount {
                let x = Double(generator.next() % 10_000) / 10_000 * size.width
                let y = Double(generator.next() % 10_000) / 10_000 * size.height
                let brightness = Double(generator.next() % 100) / 100
                context.fill(
                    Path(CGRect(x: x, y: y, width: 1, height: 1)),
                    with: .color(Color(white: brightness))
                )
            }
        }
        .allowsHitTesting(false)
    }
}

/// Tiny seeded random generator so the grain looks the same every frame.
private struct SplitMix64 {
    var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
