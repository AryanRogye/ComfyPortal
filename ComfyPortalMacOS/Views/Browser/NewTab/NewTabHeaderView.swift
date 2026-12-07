//
//  NewTabHeaderView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/29/26.
//


import SwiftUI

struct NewTabHeaderView: View {

    @Bindable var tab: WebViewModel
    var isQueryFieldFocused: FocusState<Bool>.Binding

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
                        if isQueryFieldFocused.wrappedValue == true {
                            completedStartingAnimation = true
                            return
                        }
                        orb.state = .logo
                        completedStartingAnimation = true
                    }
                }
                .onDisappear {
                    startingAnimation?.cancel()
                    startingAnimation = nil
                }
                .onChange(of: isQueryFieldFocused.wrappedValue) { _, newValue in
                    if newValue {
                        orb.state = .thinking
                    } else {
                        orb.state = .logo
                    }
                }
        } else {
            Image("ComfyPortalIcon")
                .resizable()
                .frame(width: size, height: size)
        }
    }

    private var privateLabel: some View {
        Label("Private Tab", systemImage: "eye.slash")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
    }
}
