//
//  Constants.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/22/26.
//

import SwiftUI

enum Constants {
    enum Theme {
        case light
        case dark

        init(_ scheme: ColorScheme) {
            self = scheme == .dark ? .dark : .light
        }

        var pinnedBackgroundColor: Color {
            switch self {
            case .light:
                Color.black.opacity(0.05)
            case .dark:
                Color.white.opacity(0.10)
            }
        }

        var pinnedBackgroundStrokeColor: Color {
            switch self {
            case .light:
                Color.black.opacity(0.10)
            case .dark:
                Color.white.opacity(0.14)
            }
        }

        // MARK: - Quit Dialog
        var quitSecondaryColor: Color {
            color(light: "#E5E5E5", dark: "#2E2E2E")
        }

        var windowBackground: Color {
            color(light: "#E0E0E0", dark: "#161616")
        }

        var privateWindowBackground: Color {
            color(light: "#D0C8CC", dark: "#3D1F1F")
        }

        // MARK: - Tab Background
        var tabBackground: Color {
            color(light: "#E0E0E0", dark: "#3A3A3C")
        }

        var newTabBackground: Color {
            color(light: "#FFFFFF", dark: "#000000").opacity(0.1)
        }

        var newTabPrivateBackground: Color {
            color(light: "#B8A5AC", dark: "#281818").opacity(0.5)
        }

        // MARK: - Panel Button
        var panelButtonBackgroundColor: Color {
            color(light: "#F2F2F2", dark: "#2C2C2E")
        }

        var panelButtonHoverColor: Color {
            color(light: "#E5E5E5", dark: "#3A3A3C")
        }

        var panelButtonPressedColor: Color {
            color(light: "#D6D6D6", dark: "#48484A")
        }

        var inactiveTabBackgroundDisabled: Image {
            if self == .dark {
                Image("DarkInactiveTabBackgroundDisabled")
            } else {
                Image("LightInactiveTabBackgroundDisabled")
            }
        }

        var inactiveTabBackgroundEnabled: Image {
            if self == .dark {
                Image("DarkInactiveTabBackgroundEnabled")
            } else {
                Image("LightInactiveTabBackgroundEnabled")
            }
        }

        private func color(light: String, dark: String) -> Color {
            Color(hex: self == .light ? light : dark)!
        }
    }
}
