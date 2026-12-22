//
//  AIChatIcon.swift
//  TestIconsLikeDia
//

import SwiftUI

/// A chat bubble. On hover, the sparkle turns into typing dots.
struct AIChatIcon: View {
    let isHovered: Bool

    var body: some View {
        ZStack {
            StickerBody(
                shape: ChatBubbleShape(),
                fill: LinearGradient(
                    colors: [Color(red: 0.36, green: 0.68, blue: 1), Color(red: 0.12, green: 0.4, blue: 0.95)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            Group {
                Image(systemName: "sparkles")
                    .font(.system(size: 21, weight: .semibold))
                    .scaleEffect(isHovered ? 0.3 : 1)
                    .opacity(isHovered ? 0 : 1)

                // The clock only runs while hovering.
                TimelineView(.animation(paused: !isHovered)) { timeline in
                    let time = timeline.date.timeIntervalSinceReferenceDate
                    HStack(spacing: 5) {
                        ForEach(0..<3, id: \.self) { dot in
                            Circle()
                                .frame(width: 7, height: 7)
                                // Each dot follows the same wave, slightly later than the last.
                                .offset(y: -4 * max(0, sin(time * 7 - Double(dot) * 0.8)))
                        }
                    }
                }
                .scaleEffect(isHovered ? 1 : 0.3)
                .opacity(isHovered ? 1 : 0)
            }
            .foregroundStyle(.white)
            // Center on the bubble, not on the bubble plus its tail.
            .offset(y: -4)
        }
        .frame(width: 62, height: 48)
        .stickerMotion(tilt: 6, isHovered: isHovered)
    }
}

/// A rounded bubble with a tail at the bottom left.
struct ChatBubbleShape: Shape {
    func path(in rect: CGRect) -> Path {
        let bubble = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height - 8)
        let tail = Path { path in
            path.move(to: CGPoint(x: rect.minX + 12, y: bubble.maxY - 8))
            path.addQuadCurve(
                to: CGPoint(x: rect.minX + 9, y: rect.maxY),
                control: CGPoint(x: rect.minX + 15, y: rect.maxY - 5)
            )
            path.addQuadCurve(
                to: CGPoint(x: rect.minX + 30, y: bubble.maxY - 2),
                control: CGPoint(x: rect.minX + 23, y: rect.maxY)
            )
            path.closeSubpath()
        }
        return Path(roundedRect: bubble, cornerRadius: 19).union(tail)
    }
}
