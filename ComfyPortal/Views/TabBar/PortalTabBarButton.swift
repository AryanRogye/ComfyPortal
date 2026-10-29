//
//  PortalTabBarButton.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/28/26.
//

import SwiftUI

struct PortalTabBarButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.90 : 1)
    }
}
