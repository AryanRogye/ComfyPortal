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
//    case search
//    case tabs
//    case privateBrowsing
//    case extras
//    case usageCounts
    case finish

    var id: Int { rawValue }

    /// The pose the shared orb takes while this step is on screen.
    ///
    /// Example: the extras step talks about background work,
    /// so the orb morphs into its spinning form there.
    func orbState(isPreviewingPrivate: Bool) -> OrbState {
        switch self {
        case .welcome, .appearance, .finish:
                .logo
//        case .search:
//                .thinking
//        case .tabs:
//                .logo
//        case .privateBrowsing:
//            isPreviewingPrivate ? .private : .logo
//        case .extras:
//                .orb
        }
    }
}

@Observable
final class OnboardingModel {
    private(set) var step: OnboardingStep = .welcome

    /// Which way the last move went, so pages slide in from the correct side.
    private(set) var isMovingForward = true

    var isDoneWithWelcome = false
    var isPreviewingPrivate = false
    var isFinished = false

    /// The one live orb. It flies between pages instead of being recreated.
    let orb = OrbRenderer()

    var isFirstStep: Bool { step == .welcome }
    var isLastStep: Bool { step == .finish }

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
        isMovingForward = newStep.rawValue > step.rawValue
//        if newStep != .privateBrowsing {
//            isPreviewingPrivate = false
//        }
        withAnimation(.spring(duration: 0.7, bounce: 0.18)) {
            step = newStep
        }
        syncOrbWithStep()
    }

    func syncOrbWithStep() {
        guard let orb else { return }
        orb.palette = isPreviewingPrivate ? .comfyPortalPrivate : .comfyPortal
        orb.state = step.orbState(isPreviewingPrivate: isPreviewingPrivate)
    }
}

extension Color {
    /// ComfyPortal blue. Used instead of `Color.accentColor`, which follows
    /// the system accent unless the person picked "Multicolor".
    static let comfyBlue = Color(red: 0.24, green: 0.45, blue: 0.86)
    /// The private tab red, matching the orb's private rim.
    static let comfyPrivateRed = Color(red: 0.85, green: 0.22, blue: 0.26)
}
