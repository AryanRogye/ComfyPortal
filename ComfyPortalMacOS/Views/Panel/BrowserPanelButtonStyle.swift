//
//  BrowserPanelButtonStyle.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

import SwiftUI

struct BrowserPanelButtonStyle: ButtonStyle {

    let background: Color?
    @State private var isHovering = false

    var backgroundColor: Color {
        background?.darkened(by: 0.05) ?? Color(hex: "#F2F2F2")!
    }

    var hoveringColor: Color {
        background?.darkened(by: 0.12) ?? Color(hex: "#E5E5E5")!
    }

    var pressedColor: Color {
        background?.darkened(by: 0.22) ?? Color(hex: "#D6D6D6")!
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(8)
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
