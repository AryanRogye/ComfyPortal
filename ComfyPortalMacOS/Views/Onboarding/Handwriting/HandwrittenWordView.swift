//
//  HandwrittenWordView.swift
//  ComfyPortalOnboardingUITest
//

import SwiftUI

/// A `HandwrittenWord` drawn up to `progress`, fitted into the given rect.
/// Animatable, so animating `progress` makes the pen write.
struct HandwritingShape: Shape {
    let word: HandwrittenWord
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        Path(word.path(progress: progress, transform: Self.fittingTransform(for: word, in: rect)))
    }

    /// Scales the word to fit `rect` without stretching, centered.
    static func fittingTransform(for word: HandwrittenWord, in rect: CGRect) -> CGAffineTransform {
        let scale = min(rect.width / word.bounds.width, rect.height / word.bounds.height)
        let offsetX = rect.minX + (rect.width - word.bounds.width * scale) / 2
        let offsetY = rect.minY + (rect.height - word.bounds.height * scale) / 2
        return CGAffineTransform(translationX: offsetX, y: offsetY)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: -word.bounds.minX, y: -word.bounds.minY)
    }
}

/// The "hello"-style moment: the word writes itself in one confident
/// pen movement, with a soft glow following the pen tip.
/// Click it to write it again.
///
/// Example:
/// ```swift
/// HandwrittenWordView(word: .comfyPortal, delay: 0.6)
///     .frame(height: 120)
/// ```
struct HandwrittenWordView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let word: HandwrittenWord
    var delay: Double = 0
    var duration: Double = 3.6
    /// Pen thickness in the word's own units (x-height is 40).
    var penWidth: CGFloat = 5.4

    @State private var progress: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let rect = CGRect(origin: .zero, size: proxy.size).insetBy(dx: 8, dy: 8)
            let scale = min(rect.width / word.bounds.width, rect.height / word.bounds.height)
            let lineWidth = penWidth * scale

            ZStack {
                // Soft glow under the ink.
                HandwritingShape(word: word, progress: progress)
                    .stroke(inkGradient, style: StrokeStyle(lineWidth: lineWidth * 2.2, lineCap: .round, lineJoin: .round))
                    .blur(radius: lineWidth * 1.6)
                    .opacity(colorScheme == .dark ? 0.55 : 0.3)

                HandwritingShape(word: word, progress: progress)
                    .stroke(inkGradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))

                PenTip(word: word, progress: progress, rect: rect, size: lineWidth)
            }
        }
        .aspectRatio(word.bounds.width / word.bounds.height, contentMode: .fit)
        .contentShape(.rect)
        .onTapGesture { write(after: 0) }
        .onAppear { write(after: delay) }
        .accessibilityElement()
        .accessibilityLabel("ComfyPortal")
        .accessibilityAddTraits(.isHeader)
    }

    /// Orb colors running left to right: blue into lagoon into gold.
    private var inkGradient: LinearGradient {
        let colors: [Color] = colorScheme == .dark
            ? [Color(red: 0.42, green: 0.62, blue: 1.0), Color(red: 0.55, green: 0.80, blue: 0.99), Color(red: 0.45, green: 0.92, blue: 0.80), Color(red: 0.99, green: 0.80, blue: 0.40)]
            : [Color(red: 0.13, green: 0.30, blue: 0.72), Color(red: 0.10, green: 0.48, blue: 0.80), Color(red: 0.06, green: 0.56, blue: 0.50), Color(red: 0.86, green: 0.55, blue: 0.10)]
        return LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
    }

    private func write(after delay: Double) {
        if reduceMotion {
            progress = 1
            return
        }
        // Start blank without animating the erase.
        var reset = Transaction()
        reset.disablesAnimations = true
        withTransaction(reset) { progress = 0 }
        // Slow start, confident middle, gentle landing, like a real pen.
        withAnimation(.timingCurve(0.42, 0.0, 0.30, 1.0, duration: duration).delay(delay)) {
            progress = 1
        }
    }
}

/// A small glowing dot riding on the pen tip. Fades out as the word finishes.
/// Animatable on `progress` so it follows the exact same timing as the ink.
private struct PenTip: View, Animatable {
    let word: HandwrittenWord
    var progress: CGFloat
    let rect: CGRect
    let size: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        if progress > 0, progress < 1, let point = word.penPoint(progress: progress) {
            let position = point.applying(HandwritingShape.fittingTransform(for: word, in: rect))
            // Fully lit while writing, fading over the last 6 percent.
            let fade = min(1, (1 - progress) / 0.06)
            ZStack {
                Circle()
                    .fill(.white.opacity(0.9))
                    .frame(width: size * 1.1, height: size * 1.1)
                Circle()
                    .fill(Color(red: 0.6, green: 0.85, blue: 1.0))
                    .frame(width: size * 3.2, height: size * 3.2)
                    .blur(radius: size * 1.4)
                    .opacity(0.8)
            }
            .opacity(fade)
            .position(position)
            .allowsHitTesting(false)
        }
    }
}
