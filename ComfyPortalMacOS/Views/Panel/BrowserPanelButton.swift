//
//  BrowserPanelButton.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

import SwiftUI

struct BrowserPanelButton: View {

    let iconColor: Color
    let background: Color?
    let image: String
    let size: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: image)
                .font(
                    .system(
                        size: size * 0.35,
                        weight: .regular
                    )
                )
                .foregroundStyle(iconColor)
                .frame(width: size - 10, height: size - 10)
        }
        .buttonStyle(BrowserPanelButtonStyle(background: background))
    }
}
