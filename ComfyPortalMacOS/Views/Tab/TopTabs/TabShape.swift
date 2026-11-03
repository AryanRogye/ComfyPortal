//
//  TabShape.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/5/26.
//

import SwiftUI
import CoreGraphics
import AppKit

struct TabShape: Shape, InsettableShape {
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> TabShape {
        var shape = self
        shape.insetAmount += amount
        return shape
    }
    // Fitted to the reference screenshot at its native pixel scale.
    var topRadius: CGFloat = 10
    var bottomRadius: CGFloat = 17

    func path(in rect: CGRect) -> Path {
        let rect = rect.insetBy(
            dx: insetAmount,
            dy: insetAmount
        )
        // Keep both corners tangent to the side, even at small sizes.
        let requestedTop = max(0, topRadius)
        let requestedBottom = max(0, bottomRadius)
        let scale = min(1, max(0, rect.height) / max(1, requestedTop + requestedBottom))
        let topRadius = min(requestedTop * scale, max(0, rect.width / 2))
        let bottomRadius = requestedBottom * scale

        return Path { path in
            // Start bottom-left - a bit
            path.move(to: CGPoint(x: rect.minX - bottomRadius, y: rect.maxY))

            path.addArc(
                center: CGPoint(
                    x: rect.minX - bottomRadius,
                    y: rect.maxY - bottomRadius
                ),
                radius: bottomRadius,
                startAngle: .degrees(90),
                endAngle: .degrees(0),
                clockwise: true
            )

            // Up left side
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + topRadius))

            // Top-left corner
            path.addArc(
                center: CGPoint(x: rect.minX + topRadius, y: rect.minY + topRadius),
                radius: topRadius,
                startAngle: .degrees(180),
                endAngle: .degrees(270),
                clockwise: false
            )

            // Across top
            path.addLine(to: CGPoint(x: rect.maxX - topRadius, y: rect.minY))

            // Top-right corner
            path.addArc(
                center: CGPoint(x: rect.maxX - topRadius, y: rect.minY + topRadius),
                radius: topRadius,
                startAngle: .degrees(270),
                endAngle: .degrees(360),
                clockwise: false
            )

            path.addArc(
                center: CGPoint(
                    x: rect.maxX + bottomRadius,
                    y: rect.maxY - bottomRadius
                ),
                radius: bottomRadius,
                startAngle: .degrees(180),
                endAngle: .degrees(90),
                clockwise: true
            )

            path.addLine(to: CGPoint(x: rect.minX - bottomRadius, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

#Preview {

    let variations: [(String, CGFloat, CGFloat)] = [
        // Name, topRadius, startingOffset, bottomRadiusYOffset
        ("Original",       10, 12),
        ("Tall Sweep",      9,  9),
        ("Dia",             10, 20),
        ("Balanced",        10, 15),
        ("Soft Chrome",    10, 14),
        ("Wide Sweep",      8, 18),
        ("Sharp Bottom",   10,  6),
        ("Subtle",          7,  8),
        ("Rounded",        12, 12),
        ("Flat & Wide",     6, 20),
        ("Deep Curve",      9, 14),
        ("Compact",         6,  6),
        ("Extreme Sweep",  12, 20),
    ]

    ZStack {
        Color.black.ignoresSafeArea()
        ScrollView {
            LazyVGrid(
                columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ],
                spacing: 24
            ) {
                ForEach(variations, id: \.0) { item in
                    VStack(spacing: 8) {
                        HStack {
                            TabShape(
                                topRadius: item.1,
                                bottomRadius: item.2,
                            )
                            .fill(.white)
                            .frame(width: 180, height: 40)

                            Button(action: {}) {
                                HoverBackground(cornerRadius: 12, innerColor: .black.opacity(0.1)) {
                                    Image(systemName: "plus")
                                        .frame(width: 35, height: 35)
                                        .foregroundStyle(.black)
                                        .fontWeight(.medium)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        .frame(height: 45)

                        Text(item.0)
                            .font(.caption)
                    }
                }
            }
            .padding()
            .background(.gray.opacity(0.3))
        }
    }
}
