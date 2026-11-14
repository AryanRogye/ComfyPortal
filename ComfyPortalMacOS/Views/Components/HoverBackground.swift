//
//  HoverBackground.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI

struct HoverBackground<Content: View>: View {

    @State private var isHovering = false

    var cornerRadius: CGFloat = 6
    var innerColor: Color = .white.opacity(0.15)
    var outerColor: Color = .white.opacity(0.2)
    var inactiveFillColor: Color = .clear
    var inactiveStrokeColor: Color = .clear
    var lineWidth: CGFloat = 1

    @ViewBuilder var content: Content

    var body: some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(isHovering ? innerColor : inactiveFillColor)
                    .stroke(
                        isHovering ? outerColor : inactiveStrokeColor,
                        style: .init(lineWidth: lineWidth)
                    )
            }
            .onHover { hovering in
                isHovering = hovering
            }
            .animation(.snappy(duration: 0.2), value: isHovering)
    }
}
