//
//  ComfyPortalBackground.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/28/26.
//

import SwiftUI

struct ComfyPortalBackground: View {
    var body: some View {
        ZStack {
            GeometryReader { geometry in
                ZStack {
                    Circle()
                        .fill(Color(hex: "#26362E")!)
                        .frame(width: 200, height: 200)
                        .position(x: geometry.size.width - 20, y: 100)

                    Circle()
                        .fill(Color(hex: "#26362E")!)
                        .frame(width: 200, height: 200)
                        .position(x: 50, y: geometry.size.height - 50)
                }
            }

            Rectangle()
                .fill(.ultraThinMaterial)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea()

            imageView
        }
        .ignoresSafeArea()
    }

    private var imageView: some View {
        GeometryReader { geo in
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Image("ComfyPortalIcon")
                        .resizable()
                        .frame(width: geo.size.width / 2, height: geo.size.width / 2)
                    Spacer()
                }
                .padding(.bottom)
                Spacer()
            }
        }
    }
}
