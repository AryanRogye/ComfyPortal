//
//  NotesIcon.swift
//  TestIconsLikeDia
//

import SwiftUI

/// A notepad. On hover, the pencil rewrites the page.
struct NotesIcon: View {
    let isHovered: Bool
    @State private var run: CGFloat = 0

    var body: some View {
        NotesArtwork(run: run)
            .stickerMotion(tilt: -5, isHovered: isHovered)
            .onChange(of: isHovered) {
                guard isHovered else { return }
                withAnimation(.easeInOut(duration: 1.2)) { run += 1 }
            }
    }
}

struct NotesArtwork: View, Animatable {
    var run: CGFloat

    var animatableData: CGFloat {
        get { run }
        set { run = newValue }
    }

    private let lineWidths: [CGFloat] = [28, 24, 15]

    var body: some View {
        let progress = playProgress(run)
        // Each line gets a third of the play.
        let currentLine = min(Int(progress * 3), 2)
        let currentLineProgress = step(progress, from: CGFloat(currentLine) / 3, to: CGFloat(currentLine + 1) / 3)

        ZStack(alignment: .topLeading) {
            StickerBody(
                shape: RoundedRectangle(cornerRadius: 7),
                fill: LinearGradient(
                    stops: [
                        .init(color: Color(red: 1, green: 0.67, blue: 0.2), location: 0),
                        .init(color: Color(red: 0.98, green: 0.56, blue: 0.13), location: 0.22),
                        .init(color: Color(red: 1, green: 0.98, blue: 0.91), location: 0.22),
                        .init(color: Color(red: 0.98, green: 0.94, blue: 0.82), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            ForEach(0..<3, id: \.self) { line in
                Capsule()
                    .fill(Color(red: 0.25, green: 0.22, blue: 0.2))
                    .frame(
                        width: lineWidths[line] * step(progress, from: CGFloat(line) / 3, to: CGFloat(line + 1) / 3),
                        height: 2.5
                    )
                    .offset(x: 7, y: lineY(line) - 1.25)
            }

            // The pencil's tip sits at the end of the line being written.
            StickerBody(
                shape: PencilShape(),
                fill: LinearGradient(
                    stops: [
                        .init(color: Color(red: 0.95, green: 0.5, blue: 0.55), location: 0),
                        .init(color: Color(red: 0.95, green: 0.5, blue: 0.55), location: 0.16),
                        .init(color: Color(red: 0.25, green: 0.55, blue: 0.95), location: 0.16),
                        .init(color: Color(red: 0.25, green: 0.55, blue: 0.95), location: 0.72),
                        .init(color: Color(red: 0.96, green: 0.82, blue: 0.62), location: 0.72),
                        .init(color: Color(red: 0.96, green: 0.82, blue: 0.62), location: 0.89),
                        .init(color: .black, location: 0.89)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                edge: 3
            )
            .frame(width: 8, height: 30)
            .rotationEffect(.degrees(38), anchor: .bottom)
            .offset(
                x: 7 + lineWidths[currentLine] * currentLineProgress - 4,
                y: lineY(currentLine) - 30
            )
        }
        .frame(width: 44, height: 50)
    }

    private func lineY(_ line: Int) -> CGFloat {
        21 + CGFloat(line) * 9
    }
}

/// A flat-topped pencil pointing down.
struct PencilShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY * 0.72))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY * 0.72))
            path.closeSubpath()
        }
    }
}
