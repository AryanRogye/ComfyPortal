//
//  TabShape.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/5/26.
//

import SwiftUI
import CoreGraphics
import AppKit

struct TabShape: Shape {
    var topRadius: CGFloat = 7
    var startingOffset: CGFloat = 12
    var bottomRadiusYOffset: CGFloat = 20

    func path(in rect: CGRect) -> Path {
        return Path { path in
            // Start bottom-left - a bit
            path.move(to: CGPoint(x: rect.minX - startingOffset, y: rect.maxY))

            /// control is the bottom corner area
            /// we curve to yOffsetAmount above
            path.addQuadCurve(
                to: CGPoint(x: rect.minX, y: rect.maxY - bottomRadiusYOffset),
                control: CGPoint(x: rect.minX, y: rect.maxY)
            )

            // Up left side
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + topRadius))

            // Top-left corner
            path.addQuadCurve(
                to: CGPoint(x: rect.minX + topRadius, y: rect.minY),
                control: CGPoint(x: rect.minX, y: rect.minY)
            )

            // Across top
            path.addLine(to: CGPoint(x: rect.maxX - topRadius, y: rect.minY))

            // Top-right corner
            path.addQuadCurve(
                to: CGPoint(x: rect.maxX, y: rect.minY + topRadius),
                control: CGPoint(x: rect.maxX, y: rect.minY)
            )

            /// we go down till 20 points to where it shoudl be
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - bottomRadiusYOffset))

            /// we go to 5 forward
            /// control is the bottom right area
            path.addQuadCurve(
                to: CGPoint(x: rect.maxX + startingOffset, y: rect.maxY),
                control: CGPoint(x: rect.maxX, y: rect.maxY)
            )

            path.addLine(to: CGPoint(x: rect.minX - startingOffset, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
