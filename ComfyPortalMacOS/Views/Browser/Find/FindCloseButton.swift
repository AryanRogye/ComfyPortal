//
//  FindCloseButton.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/14/26.
//

import SwiftUI

struct FindCloseButton: View {

    @Bindable var tab: WebViewModel

    var body: some View {
        Button(action: {
            tab.findController?.clearMatches()
            tab.deactivateFindOnPage()
        }) {
            Image(systemName: "xmark")
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.white.opacity(0.6))
        }
        .buttonStyle(PlainButtonStyle())
    }
}
