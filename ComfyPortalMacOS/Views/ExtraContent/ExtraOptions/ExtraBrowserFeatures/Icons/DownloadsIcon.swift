//
//  DownloadsIcon.swift
//  TestIconsLikeDia
//

import SwiftUI

/// An arrow above a tray. On hover, the arrow drops in and a new one arrives.
struct DownloadsIcon: View {
    let isHovered: Bool
    @State private var run: CGFloat = 0

    var body: some View {
        DownloadsArtwork(run: run)
            .stickerMotion(tilt: -4, isHovered: isHovered)
            .onChange(of: isHovered) {
                guard isHovered else { return }
                withAnimation(.linear(duration: 0.9)) { run += 1 }
            }
    }
}

struct DownloadsArtwork: View, Animatable {
    var run: CGFloat

    var animatableData: CGFloat {
        get { run }
        set { run = newValue }
    }

    var body: some View {
        let progress = playProgress(run)
        let fall = step(progress, from: 0, to: 0.4)
        let arrival = step(progress, from: 0.5, to: 1)
        // The tray dips as the arrow lands in it.
        let dip = 4 * sin(.pi * step(progress, from: 0.3, to: 0.65))

        ZStack(alignment: .top) {
            StickerBody(
                shape: DownArrowShape(),
                fill: LinearGradient(
                    colors: [Color(red: 0.35, green: 0.85, blue: 0.5), Color(red: 0.1, green: 0.65, blue: 0.35)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: 30, height: 33)
            // Falling speeds up (fall * fall). Arriving slows down.
            .offset(y: progress < 0.5 ? 40 * fall * fall : -22 * (1 - arrival) * (1 - arrival))
            // Fade the arrow as one piece, or its white stroke shows through the fill.
            .compositingGroup()
            .opacity(progress < 0.5 ? 1 : arrival)
            .frame(width: 60, height: 54, alignment: .top)
            // Hides the arrow once it is below the tray's rim, but leaves room above.
            .mask {
                Rectangle().padding(.top, -40).padding(.bottom, 6)
            }

            StickerBody(
                shape: TrayShape(),
                fill: LinearGradient(
                    colors: [Color(white: 0.93), Color(white: 0.74)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: 58, height: 24)
            .offset(y: 30 + dip)
        }
        .frame(width: 60, height: 54, alignment: .top)
    }
}

struct DownArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        let shaft = rect.width * 0.24
        let neck = rect.maxY - rect.width * 0.55
        return Path { path in
            path.move(to: CGPoint(x: rect.midX - shaft, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX + shaft, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX + shaft, y: neck))
            path.addLine(to: CGPoint(x: rect.maxX, y: neck))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: neck))
            path.addLine(to: CGPoint(x: rect.midX - shaft, y: neck))
            path.closeSubpath()
        }
    }
}

/// An inbox tray with a dip in the middle of its rim.
struct TrayShape: Shape {
    func path(in rect: CGRect) -> Path {
        let corner: CGFloat = 7
        return Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX + 14, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX + 19, y: rect.minY + 7))
            path.addLine(to: CGPoint(x: rect.maxX - 19, y: rect.minY + 7))
            path.addLine(to: CGPoint(x: rect.maxX - 14, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addArc(
                tangent1End: CGPoint(x: rect.maxX, y: rect.maxY),
                tangent2End: CGPoint(x: rect.minX, y: rect.maxY),
                radius: corner
            )
            path.addArc(
                tangent1End: CGPoint(x: rect.minX, y: rect.maxY),
                tangent2End: CGPoint(x: rect.minX, y: rect.minY),
                radius: corner
            )
            path.closeSubpath()
        }
    }
}
