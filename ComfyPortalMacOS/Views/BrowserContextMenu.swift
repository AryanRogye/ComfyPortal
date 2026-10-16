//
//  BrowserContextMenu.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

import SwiftUI

struct BrowserContextMenu: View {

    @Binding var showMoreInfoContextMenu: Bool
    @Binding var openNotes: Bool

    var body: some View {
        VStack {
            Button("Open Notes") { openNotes.toggle() }
        }
        .padding(14)
        .frame(width: 300)
        .foregroundStyle(Color(white: 0.12))
        .background(Color(white: 0.89), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(.black.opacity(0.08))
        }
        .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
        .padding(.top, 8)
        .transition(.opacity)
    }
}
