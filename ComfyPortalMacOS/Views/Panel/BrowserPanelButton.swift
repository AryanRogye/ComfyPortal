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

    var buttonSide: CGFloat {
        max(24, size - 8)
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: image)
                .font(.system(size: buttonSide * 0.48, weight: .medium))
                .foregroundStyle(iconColor.opacity(0.85))
                .frame(width: buttonSide, height: buttonSide)
        }
        .buttonStyle(BrowserPanelButtonStyle(background: background, cornerRadius: 7))
    }
}
