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
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: image)
                .font(
                    .system(
                        size: 16,
                        weight: .regular
                    )
                )
                .foregroundStyle(iconColor)
        }
        .buttonStyle(BrowserPanelButtonStyle(background: background))
        .padding(.vertical)
    }
}
