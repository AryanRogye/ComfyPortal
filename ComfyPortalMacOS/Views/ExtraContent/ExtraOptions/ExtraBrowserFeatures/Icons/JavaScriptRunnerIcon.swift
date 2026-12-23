//
//  JavaScriptRunnerIcon.swift
//  TestIconsLikeDia
//

import SwiftUI

/// A small console. On hover, it types '1'+1 and prints the very JavaScript answer.
struct JavaScriptRunnerIcon: View {
    let isHovered: Bool
    @State private var run: CGFloat = 0

    var body: some View {
        JavaScriptRunnerArtwork(run: run)
            .overlay(alignment: .bottomTrailing) {
                StickerBody(
                    shape: RoundedRectangle(cornerRadius: 5),
                    fill: Color(red: 0.97, green: 0.87, blue: 0.12),
                    edge: 4
                )
                .overlay {
                    Text("JS")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundStyle(.black)
                }
                .frame(width: 23, height: 18)
                .rotationEffect(.degrees(isHovered ? 14 : 6))
                .offset(x: 7, y: 6)
            }
            .stickerMotion(tilt: -4, isHovered: isHovered)
            .onChange(of: isHovered) {
                guard isHovered else { return }
                withAnimation(.linear(duration: 1)) { run += 1 }
            }
    }
}

struct JavaScriptRunnerArtwork: View, Animatable {
    var run: CGFloat

    var animatableData: CGFloat {
        get { run }
        set { run = newValue }
    }

    private let code = "'1'+1"

    var body: some View {
        let progress = playProgress(run)
        let typedCount = Int(step(progress, from: 0.1, to: 0.65) * CGFloat(code.count))

        StickerBody(
            shape: RoundedRectangle(cornerRadius: 9),
            fill: LinearGradient(
                colors: [Color(white: 0.27), Color(white: 0.1)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .overlay(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 3) {
                    Circle().fill(.red).frame(width: 4, height: 4)
                    Circle().fill(.yellow).frame(width: 4, height: 4)
                    Circle().fill(.green).frame(width: 4, height: 4)
                }
                .padding(.bottom, 2)

                HStack(spacing: 1) {
                    Text(">").foregroundStyle(.gray)
                    Text(code.prefix(typedCount)).foregroundStyle(.white)
                    // The caret shows until the answer is printed.
                    Rectangle()
                        .fill(.white)
                        .frame(width: 1.5, height: 10)
                        .opacity(progress < 0.8 ? 1 : 0)
                }

                Text("'11'")
                    .foregroundStyle(Color(red: 0.97, green: 0.87, blue: 0.12))
                    .opacity(progress < 0.8 ? 0 : 1)
            }
            .font(.system(size: 11, weight: .semibold, design: .monospaced))
            .fixedSize()
            .padding(7)
        }
        .frame(width: 62, height: 48)
    }
}
