//
//  OnboardingView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/7/26.
//

import SwiftUI

struct OnboardingView: View {

    @State private var model = OnboardingModel()

    var body: some View {
        ZStack {
            OnboardingBackground(
                isPrivate: model.isPreviewingPrivate,
                progress: Double(model.step.rawValue) / Double(OnboardingStep.allCases.count - 1)
            )

            VStack {
                page(for: model.step)

                if model.isDoneWithWelcome {
                    OnboardingFooter()
                        .padding(.horizontal, 36)
                        .padding(.bottom, 28)
                }
            }
        }
        .environment(model)
        .modifier(OrbHostWhenAvailable(renderer: model.orb))
        .frame(width: 940, height: 640)
    }

    @ViewBuilder
    private func page(for step: OnboardingStep) -> some View {
        switch step {
        case .welcome: WelcomePage()
        case .appearance: AppearancePage()
        default: EmptyView()
//        case .search: SearchPage()
//        case .tabs: TabsPage()
//        case .privateBrowsing: PrivateBrowsingPage()
//        case .extras: ExtrasPage()
//        case .usageCounts: UsageCountsPage()
//        case .finish: FinishPage()
        }
    }

}

/// Hosts the live orb overlay, or nothing when Metal is unavailable.
/// Pages fall back to a static symbol in that case (see `OrbSlot`).
private struct OrbHostWhenAvailable: ViewModifier {
    let renderer: OrbRenderer?

    func body(content: Content) -> some View {
        if let renderer {
            content.orbHost(renderer: renderer)
        } else {
            content
        }
    }
}
