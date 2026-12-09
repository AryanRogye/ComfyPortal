//
//  HandwritingGlyphs.swift
//  ComfyPortalOnboardingUITest
//
//  Hand-drawn single-line cursive for "ComfyPortal", in the spirit of
//  the Mac's "hello" setup screen. CoreGraphics only, no SwiftUI, so it
//  can also be rendered from a command-line script while tuning letters.
//

import CoreGraphics
import Foundation

/// One cubic Bezier piece: two control points and an end point.
struct HandwritingCurve {
    let control1: CGPoint
    let control2: CGPoint
    let end: CGPoint
}

/// One pen-down movement. The pen lifts between strokes.
struct HandwritingStroke {
    let start: CGPoint
    let curves: [HandwritingCurve]
}

/// A word written as strokes, plus the sampled polyline used to draw it
/// up to any point along its total length.
///
/// Coordinates are authored upright, y down, with the baseline at 100
/// and the x-height at 60. `slant` leans the whole word like handwriting.
struct HandwrittenWord {
    let strokes: [HandwritingStroke]
    /// Each stroke flattened into points, already slanted.
    let polylines: [[CGPoint]]
    /// Running length at every point of every polyline.
    let cumulativeLengths: [[CGFloat]]
    let totalLength: CGFloat
    let bounds: CGRect

    init(strokes: [HandwritingStroke], slant: CGFloat = 0.22, samplesPerCurve: Int = 28) {
        self.strokes = strokes
        var polylines: [[CGPoint]] = []
        var cumulativeLengths: [[CGFloat]] = []
        var runningLength: CGFloat = 0
        var minX = CGFloat.infinity, minY = CGFloat.infinity
        var maxX = -CGFloat.infinity, maxY = -CGFloat.infinity

        /// Leans a point to the right the higher it sits above the baseline.
        func slanted(_ point: CGPoint) -> CGPoint {
            CGPoint(x: point.x + (100 - point.y) * slant, y: point.y)
        }

        for stroke in strokes {
            var points: [CGPoint] = [slanted(stroke.start)]
            var lengths: [CGFloat] = [runningLength]
            var current = stroke.start
            for curve in stroke.curves {
                for sampleIndex in 1...samplesPerCurve {
                    let t = CGFloat(sampleIndex) / CGFloat(samplesPerCurve)
                    let point = slanted(Self.pointOnCubic(from: current, curve: curve, t: t))
                    runningLength += hypot(point.x - points[points.count - 1].x, point.y - points[points.count - 1].y)
                    points.append(point)
                    lengths.append(runningLength)
                }
                current = curve.end
            }
            for point in points {
                minX = min(minX, point.x); maxX = max(maxX, point.x)
                minY = min(minY, point.y); maxY = max(maxY, point.y)
            }
            polylines.append(points)
            cumulativeLengths.append(lengths)
        }

        self.polylines = polylines
        self.cumulativeLengths = cumulativeLengths
        self.totalLength = runningLength
        self.bounds = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    static func pointOnCubic(from start: CGPoint, curve: HandwritingCurve, t: CGFloat) -> CGPoint {
        let u = 1 - t
        let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
        return CGPoint(
            x: a * start.x + b * curve.control1.x + c * curve.control2.x + d * curve.end.x,
            y: a * start.y + b * curve.control1.y + c * curve.control2.y + d * curve.end.y
        )
    }

    /// The word drawn up to `progress` (0...1) of its total length.
    /// Strokes are written in order, so later strokes appear only once
    /// earlier ones are finished, just like a pen.
    func path(progress: CGFloat, transform: CGAffineTransform = .identity) -> CGPath {
        let path = CGMutablePath()
        let targetLength = max(0, min(progress, 1)) * totalLength
        for (strokeIndex, points) in polylines.enumerated() {
            let lengths = cumulativeLengths[strokeIndex]
            guard lengths[0] < targetLength else { break }
            path.move(to: points[0], transform: transform)
            for index in 1..<points.count {
                if lengths[index] <= targetLength {
                    path.addLine(to: points[index], transform: transform)
                } else {
                    // Finish exactly at the target length inside this segment.
                    let segment = lengths[index] - lengths[index - 1]
                    let fraction = segment > 0 ? (targetLength - lengths[index - 1]) / segment : 0
                    let previous = points[index - 1]
                    let partial = CGPoint(
                        x: previous.x + (points[index].x - previous.x) * fraction,
                        y: previous.y + (points[index].y - previous.y) * fraction
                    )
                    path.addLine(to: partial, transform: transform)
                    return path
                }
            }
        }
        return path
    }

    /// Where the pen is at `progress`, used for the glowing pen tip.
    func penPoint(progress: CGFloat) -> CGPoint? {
        let targetLength = max(0, min(progress, 1)) * totalLength
        for (strokeIndex, points) in polylines.enumerated() {
            let lengths = cumulativeLengths[strokeIndex]
            guard let last = lengths.last, targetLength <= last else { continue }
            guard lengths[0] <= targetLength else { return nil }
            for index in 1..<points.count where lengths[index] >= targetLength {
                let segment = lengths[index] - lengths[index - 1]
                let fraction = segment > 0 ? (targetLength - lengths[index - 1]) / segment : 0
                return CGPoint(
                    x: points[index - 1].x + (points[index].x - points[index - 1].x) * fraction,
                    y: points[index - 1].y + (points[index].y - points[index - 1].y) * fraction
                )
            }
            return points.last
        }
        return polylines.last?.last
    }
}

// MARK: - ComfyPortal Letterforms

extension HandwrittenWord {
    /// "ComfyPortal" in four strokes: "Comfy", "P", "ortal", and the t's
    /// crossbar, which is added last like dotting an i.
    static let comfyPortal = HandwrittenWord(strokes: [
        comfyStroke,
        capitalPStroke,
        ortalStroke,
        tCrossbarStroke,
    ])

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private static func c(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x: CGFloat, _ y: CGFloat) -> HandwritingCurve {
        HandwritingCurve(control1: p(x1, y1), control2: p(x2, y2), end: p(x, y))
    }

    /// C, o, m, f, y.
    private static let comfyStroke = HandwritingStroke(start: p(78, 28), curves: [
        // C: hook, over the top, down the back, around the bottom.
        c(82, 18, 70, 8, 55, 8),
        c(30, 8, 12, 40, 12, 62),
        c(12, 88, 30, 102, 50, 100),
        // Up the outside of the o, then over its top.
        c(66, 98, 78, 62, 95, 58),
        c(101, 57, 106, 59, 108, 61),
        // o: counterclockwise.
        c(100, 58, 85, 66, 85, 80),
        c(85, 93, 93, 100, 100, 100),
        c(109, 100, 115, 91, 115, 80),
        c(115, 68, 110, 60, 106, 60),
        // o's little exit loop.
        c(104, 62, 108, 68, 118, 66),
        // m: three rounded humps.
        c(122, 64, 124, 60, 128, 60),
        c(133, 60, 135, 70, 135, 100),
        c(135, 72, 140, 60, 148, 60),
        c(156, 60, 160, 70, 160, 100),
        c(160, 72, 165, 60, 173, 60),
        c(181, 60, 185, 70, 185, 92),
        c(185, 99, 190, 102, 196, 98),
        // f: tall upper loop, stem, lower loop.
        c(208, 88, 222, 50, 222, 25),
        c(222, 10, 212, 6, 209, 16),
        c(206, 28, 209, 70, 209, 100),
        c(209, 125, 208, 140, 204, 146),
        c(200, 152, 195, 146, 199, 136),
        c(203, 122, 218, 108, 226, 98),
        // y: cup, then descender loop.
        c(229, 94, 230, 72, 233, 62),
        c(233, 80, 234, 98, 244, 98),
        c(252, 98, 257, 85, 258, 62),
        c(258, 90, 258, 120, 254, 140),
        c(250, 155, 236, 156, 238, 145),
        c(240, 132, 258, 110, 276, 95),
    ])

    /// P: stem up, then the bowl. The pen lifts after it.
    private static let capitalPStroke = HandwritingStroke(start: p(296, 102), curves: [
        c(298, 70, 300, 40, 302, 12),
        c(325, 4, 350, 12, 348, 32),
        c(346, 52, 322, 58, 306, 53),
    ])

    /// o, r, t, a, l.
    private static let ortalStroke = HandwritingStroke(start: p(371, 99), curves: [
        // o: starts and closes at its base, so the r can rise from there.
        c(376, 97, 378, 89, 378, 79),
        c(378, 67, 372, 60, 364, 60),
        c(355, 60, 349, 68, 349, 79),
        c(349, 92, 356, 100, 364, 100),
        c(368, 100, 371, 99.6, 374, 99),
        // r: sweep up from the o's base to the peak, small shoulder, then down.
        // Run along the baseline a moment before climbing, so the r stands apart.
        c(380, 98, 385, 93, 388, 80),
        c(390, 70, 391, 60, 392, 50),
        c(394, 55, 398, 58, 403, 57),
        c(403, 70, 402, 90, 404, 100),
        c(406, 102, 412, 100, 418, 92),
        // t: up and back down.
        c(422, 75, 426, 50, 428, 28),
        c(426, 50, 424, 85, 426, 96),
        c(428, 102, 432, 101, 436, 97),
        // a: rise to the top right, oval, then stem.
        c(440, 88, 442, 62, 458, 58),
        c(464, 57, 468, 59, 470, 61),
        c(460, 57, 448, 66, 448, 80),
        c(448, 94, 455, 100, 461, 99),
        c(469, 98, 473, 86, 474, 62),
        c(473, 80, 473, 95, 475, 98),
        c(477, 101, 483, 100, 489, 92),
        // l: tall loop, tail.
        c(499, 75, 509, 40, 509, 20),
        c(509, 8, 499, 8, 498, 20),
        c(497, 50, 497, 90, 501, 98),
        c(505, 103, 513, 100, 523, 90),
    ])

    private static let tCrossbarStroke = HandwritingStroke(start: p(417, 51), curves: [
        c(425, 49, 436, 48, 446, 46),
    ])
}
