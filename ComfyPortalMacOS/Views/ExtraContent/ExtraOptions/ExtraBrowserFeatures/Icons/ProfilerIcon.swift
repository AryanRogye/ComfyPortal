//
//  ProfilerIcon.swift
//  TestIconsLikeDia
//

import SwiftUI

/// A usage gauge. On hover, the needle swings into the red.
struct ProfilerIcon: View {
    let isHovered: Bool

    var body: some View {
        // 0 is an empty gauge and 1 is a full one.
        let level = isHovered ? 0.86 : 0.3

        ZStack {
            StickerBody(
                shape: Circle(),
                fill: LinearGradient(
                    colors: [Color(red: 0.2, green: 0.25, blue: 0.36), Color(red: 0.08, green: 0.1, blue: 0.17)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            // The gauge covers 240 of the circle's 360 degrees, open at the bottom.
            Group {
                Circle()
                    .trim(from: 0, to: 240.0 / 360)
                    .stroke(.white.opacity(0.18), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                Circle()
                    .trim(from: 0, to: 240.0 / 360 * level)
                    .stroke(
                        AngularGradient(
                            stops: [
                                .init(color: .green, location: 0),
                                .init(color: .yellow, location: 0.35),
                                .init(color: .red, location: 0.6),
                                // Colors the rounded start cap, which pokes out before 0 degrees.
                                .init(color: .red, location: 0.8),
                                .init(color: .green, location: 0.8)
                            ],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 5, lineCap: .round)
                    )
            }
            .rotationEffect(.degrees(150))
            .padding(8)

            Capsule()
                .fill(.white)
                .frame(width: 3, height: 16)
                .offset(y: -8)
                .rotationEffect(.degrees(-120 + 240 * level))

            Circle()
                .fill(.white)
                .frame(width: 8, height: 8)
        }
        .frame(width: 54, height: 54)
        // Looser than the sticker's own spring, so the needle overshoots.
        .animation(.spring(duration: 0.6, bounce: 0.6), value: isHovered)
        .stickerMotion(tilt: 5, isHovered: isHovered)
    }
}
