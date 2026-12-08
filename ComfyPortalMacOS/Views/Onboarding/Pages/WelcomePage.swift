//
//  WelcomePage.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/7/26.
//

import SwiftUI

/// Big orb, big hello. The orb "wakes up" with a short thinking swirl,
/// then invites a flick.
struct WelcomePage: View {
    @Environment(OnboardingModel.self) private var model
    @State private var showsFlickHint = false

    private var handwrittenDuration: CGFloat { 3.6 }
    private var browserThatFeelsLikeHomeDelay: CGFloat { handwrittenDuration + 0.3 }

    var body: some View {
        VStack(spacing: 6) {
            Spacer(minLength: 0)

            OrbSlot(step: .welcome, size: 190)

            RevealText(
                Text("Welcome to")
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.mix(with: .gray, by: 0.5)),
                delay: 0.3,
                duration: 0.7
            )
            // The pillow only fills the middle of its slot, so pull the text up.
            .padding(.top, -40)

            // Writes itself like the Mac's "hello". Click to write it again.
            HandwrittenWordView(word: .comfyPortal, delay: 0.7, duration: handwrittenDuration)
                .frame(height: 136)

            Text("A browser that feels at home on your Mac.")
                .font(.system(size: 17))
                .foregroundStyle(.white.mix(with: .gray, by: 0.5))
                .offset(y: 10)
                .staggeredAppear(delay: browserThatFeelsLikeHomeDelay)

            Spacer(minLength: 0)

            flickHint
                .opacity(showsFlickHint ? 1 : 0)
                .offset(y: showsFlickHint ? 0 : 6)
                .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity)
        .task {
            await playWakeUp()
        }
    }

    private var flickHint: some View {
        Label("Psst. The pillow spins. Give it a flick.", systemImage: "hand.draw")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .glassCapsule()
    }

    /// Resting -> thinking swirl while the name is written -> resting with a welcome spin.
    /// Cancelled automatically if the page goes away.
    private func playWakeUp() async {
        guard let orb = model.orb else { return }

        /// Rest For 0.6 seconds
        try? await Task.sleep(for: .seconds(0.6))

        /// Make sure task isnt cancelled and step is welcome
        guard !Task.isCancelled, model.step == .welcome else { return }

        /// Orb state set to thinking while the name is being written, settle as the pen lifts.
        orb.state = .thinking

        /// Rest for the handwritting and a tiny 0.1 delay
        try? await Task.sleep(for: .seconds(handwrittenDuration + 0.1))

        /// Make sure task isnt cancelled and step is welcome
        guard !Task.isCancelled, model.step == .welcome else { return }

        /// Set to logo
        orb.state = .logo
        model.flickOrb(strength: 9)

        /// Rest For a Second
        try? await Task.sleep(for: .seconds(1))

        /// Make sure task isnt cancelled and step is welcome
        guard !Task.isCancelled, model.step == .welcome else { return }

        /// Set Flags
        withAnimation(.spring(duration: 0.7, bounce: 0.3)) {
            showsFlickHint = true
            model.isDoneWithWelcome = true
        }
    }
}

