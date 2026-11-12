//
//  FindCloseButton.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/14/26.
//

import SwiftUI

struct FindCloseButton: View {

    @Environment(\.colorScheme) var colorScheme
    @Bindable var tab: WebViewModel
    let secondaryColor: Color

    var body: some View {
        Button(action: {
            tab.findController?.clearMatches()
            tab.deactivateFindOnPage()
        }) {
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 22, height: 22)
                .foregroundStyle(secondaryColor.opacity(0.4))
        }
        .buttonStyle(
            EnhancedFindButtonStyle(
                colorScheme: colorScheme,
                isEnabled: true
            )
        )
    }
}
