//
//  BrowserPanelButtonStyle.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

import SwiftUI

struct BrowserPanelButtonStyle: ButtonStyle {

    @Environment(\.colorScheme) private var colorScheme

    private var theme: Constants.Theme {
        Constants.Theme(colorScheme)
    }

    let background: Color?
    var cornerRadius: CGFloat = 7
    @State private var isHovering = false

    var hoveringColor: Color {
        if let background {
            return background.darkened(by: 0.10)
        }
        return theme.panelButtonHoverColor.opacity(0.7)
    }

    var pressedColor: Color {
        if let background {
            return background.darkened(by: 0.18)
        }
        return theme.panelButtonPressedColor.opacity(0.85)
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(
                        configuration.isPressed ? pressedColor :
                            isHovering ? hoveringColor :
                            Color.clear
                    )
            }
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius))
            .onHover { hovering in
                withAnimation(.easeOut(duration: 0.12)) {
                    isHovering = hovering
                }
            }
            .scaleEffect(configuration.isPressed ? 0.92 : (isHovering ? 1.04 : 1.0))
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: isHovering)
    }
}
