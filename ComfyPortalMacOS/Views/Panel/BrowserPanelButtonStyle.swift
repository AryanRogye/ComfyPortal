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
    @State private var isHovering = false

    var backgroundColor: Color {
        background?.darkened(by: 0.05) ?? theme.panelButtonBackgroundColor
    }

    var hoveringColor: Color {
        background?.darkened(by: 0.12) ?? theme.panelButtonHoverColor
    }

    var pressedColor: Color {
        background?.darkened(by: 0.22) ?? theme.panelButtonPressedColor
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                RoundedRectangle(cornerRadius: 8)
                    .fill(
                        configuration.isPressed ? pressedColor :
                            isHovering ? hoveringColor :
                            backgroundColor
                    )
            }
            .onHover {
                isHovering = $0
            }
            .animation(.easeInOut(duration: 0.15), value: isHovering)
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.easeInOut(duration: 0.15), value: configuration.isPressed)
    }
}
