//
//  DownloadAnimationView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/18/26.
//

import SwiftUI

struct DownloadAnimationView: View {

    let downloadLocationStart: CGPoint
    let downloadLocationEnd: CGPoint
    let downloadLocationURL: URL
    let onFinish: () -> Void

    @State private var position: CGPoint?
    @State private var scale: CGFloat = 1
    @State private var opacity: Double = 1
    @State private var rotation: Double = -15

    var body: some View {
        Image(systemName: "arrow.down.circle.fill")
            .font(.system(size: 38))
            .foregroundStyle(.blue)
            .shadow(color: .blue.opacity(0.6), radius: 14)
            .scaleEffect(scale)
            .rotationEffect(.degrees(rotation))
            .opacity(opacity)
            .position(position ?? downloadLocationStart)
            .onAppear {
                position = downloadLocationStart

                // Fly toward Downloads
                withAnimation(.easeInOut(duration: 1.8)) {
                    position = downloadLocationEnd
                    scale = 0.35
                    rotation = 360
                }
            }
            .task {
                // Wait until it reaches the destination
                try? await Task.sleep(for: .milliseconds(1800))
                guard !Task.isCancelled else { return }

                // Little landing effect
                withAnimation(.spring(duration: 0.3, bounce: 0.5)) {
                    scale = 0.65
                }

                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }

                // Disappear into Downloads
                withAnimation(.easeOut(duration: 0.25)) {
                    scale = 0
                    opacity = 0
                }

                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }

                onFinish()
            }
    }
}
