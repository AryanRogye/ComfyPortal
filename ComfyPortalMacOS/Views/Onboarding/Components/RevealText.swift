//
//  RevealText.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/8/26.
//

import SwiftUI

/// A `Text` that reveals itself with `RevealTextRenderer` when it appears.
///
/// Example:
/// ```swift
/// RevealText(Text("Welcome"), delay: 0.3)
/// ```
struct RevealText: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let text: Text
    var delay: Double = 0
    var duration: Double = 1.1

    @State private var progress: Double = 0

    init(_ text: Text, delay: Double = 0, duration: Double = 1.1) {
        self.text = text
        self.delay = delay
        self.duration = duration
    }

    var body: some View {
        text
            .textRenderer(RevealTextRenderer(progress: progress))
            .onAppear {
                if reduceMotion {
                    progress = 1
                    return
                }
                withAnimation(.easeOut(duration: duration).delay(delay)) {
                    progress = 1
                }
            }
    }
}

/// Draws text glyph by glyph, each one fading up out of a blur.
///
/// `progress` 0 hides everything, 1 shows everything. Glyphs overlap
/// by `spread`, so a few are mid-reveal at any moment.
private struct RevealTextRenderer: TextRenderer {
    var progress: Double
    var spread: Double = 7

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let slices = layout.flatMap { line in line.flatMap { run in run } }
        let total = Double(slices.count)
        for (index, slice) in slices.enumerated() {
            let local = min(max((progress * (total + spread) - Double(index)) / spread, 0), 1)
            if local == 0 { continue }
            // Ease out so each glyph lands softly.
            let eased = 1 - pow(1 - local, 3)
            var copy = context
            copy.opacity = eased
            if eased < 1 {
                copy.addFilter(.blur(radius: (1 - eased) * 9))
            }
            copy.translateBy(x: 0, y: (1 - eased) * 12)
            copy.draw(slice)
        }
    }
}
