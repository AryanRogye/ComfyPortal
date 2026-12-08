//
//  FinishPage.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/8/26.
//

import SwiftUI
import Defaults

/// The orb comes back to center stage, does a victory spin,
/// and the person's choices are lined up underneath.
struct FinishPage: View {
    @Environment(OnboardingModel.self) private var model
    @ObservedObject private var appearanceManager = AppAppearanceManager.shared

    @Default(.searchEngine)
    private var searchEngine: SearchEngine

    var body: some View {
        VStack(spacing: 8) {
            Spacer(minLength: 0)

            OrbSlot(step: .finish, size: 190)

            RevealText(
                Text("You're all set")
                    .font(.system(size: 44, weight: .bold, design: .rounded)),
                delay: 0.35,
                duration: 1.0
            )
            .padding(.top, -16)

            Text("Get comfy. Your first tab is waiting.")
                .font(.system(size: 16))
                .foregroundStyle(.secondary)
                .staggeredAppear(delay: 0.8)

            VersionedGlassEffectContainer(spacing: 10) {
                HStack(spacing: 10) {
                    choiceChip(symbol: appearanceManager.appearance.symbolName, title: appearanceManager.appearance.rawValue, step: .appearance)
                        .staggeredAppear(delay: 1.0)
//                    choiceChip(symbol: searchEngine.symbolName, title: searchEngine.rawValue, step: .search)
//                        .staggeredAppear(delay: 1.1)
                    //                    choiceChip(
                    //                        symbol: model.shareWeeklyUsageCount ? "chart.bar.fill" : "chart.bar",
                    //                        title: model.shareWeeklyUsageCount ? "Counted weekly" : "Not counted",
                    //                        step: .usageCounts
                    //                    )
                    //                    .staggeredAppear(delay: 1.2)
                }
            }
            .padding(.top, 18)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .task {
            try? await Task.sleep(for: .seconds(0.75))
            guard !Task.isCancelled else { return }
            model.flickOrb(strength: 14)
        }
    }

    /// A summary of one choice. Clicking it jumps back to that step.
    private func choiceChip(symbol: String, title: String, step: OnboardingStep) -> some View {
        Button {
            model.move(to: step)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                Image(systemName: "pencil")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
        .glassCapsule()
        .help("Change")
    }
}
