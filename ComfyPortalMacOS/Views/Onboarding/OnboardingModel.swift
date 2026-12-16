//
//  OnboardingModel.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/7/26.
//

import Foundation
import SwiftUI

/// Every screen of the onboarding, in the order people see them.
enum OnboardingStep: Int, CaseIterable, Identifiable {
    case welcome
    case appearance
    case search
    case privacy
#if canImport(MCPKit)
    case mcp
#endif
    case extras
//    case tabs
//    case privateBrowsing
    case finish

    var id: Int { rawValue }

    /// The pose the shared orb takes while this step is on screen.
    ///
    /// Example: the extras step talks about background work,
    /// so the orb morphs into its spinning form there.
    var orbState: OrbState {
        switch self {
        case .welcome, .appearance, .privacy, .finish:
                .logo
        case .search:
                .thinking
        case .extras:
                .orb
#if canImport(MCPKit)
        case .mcp:
                .orb
#endif
//        case .tabs:
//                .logo
        }
    }
}

@Observable
final class OnboardingModel {
    private(set) var step: OnboardingStep = .welcome

    var isDoneWithWelcome = false
    var isFinished = false

    /// The one live orb. It flies between pages instead of being recreated.
    let orb = OrbRenderer()

    var isFirstStep: Bool { step == .welcome }

    /// Flicks the orb like a quick mouse drag, so it spins a few turns
    /// and springs back to face forward. Uses the renderer's own drag path,
    /// so the motion matches what a real flick feels like.
    ///
    /// Example: `strength` 12 gives roughly two turns.
    func flickOrb(strength: CGFloat = 12) {
        guard let orb else { return }
        orb.beginDrag()
        orb.drag(byPoints: CGSize(width: strength, height: 0))
        orb.endDrag()
    }

    func goForward() {
        guard let next = OnboardingStep(rawValue: step.rawValue + 1) else {
            withAnimation(.easeInOut(duration: 0.6)) {
                isFinished = true
            }
            return
        }
        move(to: next)
    }

    func goBack() {
        guard let previous = OnboardingStep(rawValue: step.rawValue - 1) else { return }
        move(to: previous)
    }

    func move(to newStep: OnboardingStep) {
        guard newStep != step else { return }
        withAnimation(.spring(duration: 0.7, bounce: 0.18)) {
            step = newStep
        }
        syncOrbWithStep()
    }

    func syncOrbWithStep() {
        guard let orb else { return }
        orb.palette = .comfyPortal
        orb.state = step.orbState
    }
}

extension Color {
    /// ComfyPortal blue. Used instead of `Color.accentColor`, which follows
    /// the system accent unless the person picked "Multicolor".
    static let comfyBlue = Color(red: 0.24, green: 0.45, blue: 0.86)
}
