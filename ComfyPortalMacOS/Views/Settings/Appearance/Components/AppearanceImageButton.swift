//
//  AppearanceImageButton.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/13/26.
//

import SwiftUI

struct AppearanceImageButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.smooth(duration: 0.2), value: configuration.isPressed)
    }
}
