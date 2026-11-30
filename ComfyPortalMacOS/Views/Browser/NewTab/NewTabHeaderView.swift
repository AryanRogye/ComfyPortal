//
//  NewTabHeaderView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/29/26.
//


import SwiftUI

struct NewTabHeaderView: View {

    @Bindable var tab: WebViewModel

    @State private var orb = OrbRenderer()

    var size: CGFloat {
        orb == nil ? 120 : 170
    }

    var spacing: CGFloat {
        orb == nil ? 12 : 4
    }

    @State private var startingAnimation: Task<Void, Never>?
    @State private var completedStartingAnimation = false

    var body: some View {
        VStack(spacing: spacing) {
            icon

            appName

            if tab.isPrivate {
                privateLabel
            }
        }
    }

    @ViewBuilder
    private var icon: some View {
        if let orb {
            OrbView(renderer: orb)
                .frame(width: size, height: size)
                .onAppear {
                    if completedStartingAnimation { return }
                    startingAnimation = Task {
                        try? await Task.sleep(for: .seconds(1))
                        if Task.isCancelled { return }
                        orb.state = .thinking
                        try? await Task.sleep(for: .seconds(2))
                        if Task.isCancelled { return }
                        orb.state = .logo
                        completedStartingAnimation = true
                    }
                }
                .onDisappear {
                    startingAnimation?.cancel()
                    startingAnimation = nil
                }
        } else {
            Image("ComfyPortalIcon")
                .resizable()
                .frame(width: size, height: size)
        }
    }

    private var appName: some View {
        Text("ComfyPortal")
            .font(.system(size: 34, weight: .semibold, design: .rounded))
            .foregroundStyle(.primary)
    }

    private var privateLabel: some View {
        Label("Private Tab", systemImage: "eye.slash")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
    }
}
