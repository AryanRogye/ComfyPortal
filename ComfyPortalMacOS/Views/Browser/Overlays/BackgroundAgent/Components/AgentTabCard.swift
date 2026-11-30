//
//  AgentTabCard.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/30/26.
//

import SwiftUI

struct AgentTabCard: View {

    let tab: WebViewModel
    let snapshot: NSImage?
    let size: CGSize
    let isFront: Bool

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.background)

            if let snapshot {
                Image(nsImage: snapshot)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height, alignment: .top)
                    .transition(.opacity)
            } else {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(.rect(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(.primary.opacity(isFront ? 0.18 : 0.12))
        }
        .shadow(color: .black.opacity(isFront ? 0.35 : 0.2), radius: isFront ? 18 : 8, y: isFront ? 8 : 4)
        .animation(.easeOut(duration: 0.25), value: snapshot)
        .animation(.easeOut(duration: 0.3), value: isFront)
    }
}
