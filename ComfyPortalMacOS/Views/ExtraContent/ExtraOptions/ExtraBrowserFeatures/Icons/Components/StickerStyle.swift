//
//  StickerStyle.swift
//  TestIconsLikeDia
//

import SwiftUI

/// A shape that looks like a cut-out sticker: white edge, fill, thin outline.
struct StickerBody<S: Shape, Fill: ShapeStyle>: View {
    let shape: S
    let fill: Fill
    var edge: CGFloat = 5

    var body: some View {
        ZStack {
            // The fill covers the inner half of this stroke, so only the outer half shows.
            shape.stroke(.white, style: StrokeStyle(lineWidth: edge, lineJoin: .round))
            shape.fill(fill)
            shape.stroke(.black.opacity(0.12), lineWidth: 0.5)
        }
    }
}

extension View {
    /// Adds the shadow and resting tilt. On hover the sticker grows and tips the other way.
    func stickerMotion(tilt: Double, isHovered: Bool) -> some View {
        self
            .compositingGroup()
            .shadow(color: .black.opacity(0.18), radius: 1, y: 0.5)
            .shadow(color: .black.opacity(0.14), radius: isHovered ? 8 : 4, y: isHovered ? 5 : 2)
            .rotationEffect(.degrees(isHovered ? -tilt * 0.6 : tilt))
            .scaleEffect(isHovered ? 1.12 : 1)
            .animation(.spring(duration: 0.35, bounce: 0.45), value: isHovered)
    }
}

/// Icons that play once per hover count their plays in `run`: 0 -> 1 -> 2...
/// This returns how far through the current play we are. A whole number means finished.
///
/// playProgress(1.25) == 0.25
/// playProgress(2) == 1
func playProgress(_ run: CGFloat) -> CGFloat {
    let fraction = run - run.rounded(.down)
    return fraction == 0 ? 1 : fraction
}

/// Maps part of a play to 0...1, so one value can drive several steps.
///
/// step(0.5, from: 0.4, to: 0.6) == 0.5
func step(_ progress: CGFloat, from start: CGFloat, to end: CGFloat) -> CGFloat {
    min(max((progress - start) / (end - start), 0), 1)
}
