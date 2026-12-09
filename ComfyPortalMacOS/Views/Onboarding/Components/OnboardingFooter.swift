//
//  OnboardingFooter.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/8/26.
//

import SwiftUI

/// Progress dots on the left, Back and Continue on the right.
struct OnboardingFooter: View {

    @Environment(OnboardingModel.self) private var model
    let onEnd: () -> Void

    var body: some View {
        HStack {
            ProgressDots()

            Spacer()

            VersionedGlassEffectContainer(spacing: 12) {
                HStack(spacing: 10) {
                    if !model.isFirstStep {
                       backButton
                    }

                    continueButton
                }
                .animation(.spring(duration: 0.5, bounce: 0.25), value: model.isFirstStep)
                .animation(.easeInOut(duration: 0.4), value: model.step)
            }
        }
        .frame(height: 44)
    }

    private var backButton: some View {
        Button {
            model.goBack()
        } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 22, height: 22)
        }
        .glassButtonStyle()
        .controlSize(.large)
        .tint(nil)
        .keyboardShortcut(.leftArrow, modifiers: [])
        .help("Back")
        .transition(.scale.combined(with: .opacity))
    }

    private var continueButton: some View {
        Button {
            if model.step == .finish {
                onEnd()
            } else {
                model.goForward()
            }
        } label: {
            Text(continueTitle)
                .font(.system(size: 13, weight: .semibold))
                .contentTransition(.interpolate)
                .padding(.horizontal, 10)
                .frame(minWidth: 96)
        }
        .glassProminentButtonStyle()
        .controlSize(.large)
        .tint(Color.comfyBlue)
        .keyboardShortcut(.defaultAction)
    }

    private var continueTitle: String {
        switch model.step {
        case .welcome: "Get Started"
        case .finish: "Start Browsing"
        default: "Continue"
        }
    }
}

/// One capsule per step. The current step stretches into a pill.
/// Steps already visited can be clicked to jump back.
private struct ProgressDots: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        HStack(spacing: 6) {
            ForEach(OnboardingStep.allCases) { step in
                let isCurrent = step == model.step
                let isVisited = step.rawValue < model.step.rawValue
                Button {
                    model.move(to: step)
                } label: {
                    Capsule()
                        .fill(isCurrent ? AnyShapeStyle(.primary) : AnyShapeStyle(.primary.opacity(isVisited ? 0.45 : 0.18)))
                        .frame(width: isCurrent ? 22 : 6, height: 6)
                        .contentShape(.rect.inset(by: -4))
                }
                .buttonStyle(.plain)
                .disabled(!isVisited)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .glassCapsule()
        .animation(.spring(duration: 0.5, bounce: 0.3), value: model.step)
    }
}
