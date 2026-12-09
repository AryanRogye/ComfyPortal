//
//  AppearancePage.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/8/26.
//

import SwiftUI

/// Light, Dark or System. Picking one restyles the onboarding right away.
struct AppearancePage: View {
    @Environment(OnboardingModel.self) private var model
    @ObservedObject var appearanceManager = AppAppearanceManager.shared

    var body: some View {
        OnboardingPageLayout(
            step: .appearance,
            eyebrow: "Appearance",
            title: "Light, dark, or both",
            message: "Pick how ComfyPortal looks. This window changes as you choose, so try them all. You can switch any time in Settings → Appearance."
        ) {
            DemoPanel {
                HStack(spacing: 14) {
                    ForEach(AppAppearance.allCases) { appearance in
                        AppearanceCard(
                            appearance: appearance,
                            isSelected: appearanceManager.appearance == appearance
                        ) {
                            withAnimation(.smooth(duration: 0.45)) {
                                appearanceManager.appearance = appearance
                                postAppAppearanceDidChange()
                            }
                        }
                    }
                }
            }
        }
    }


    /// - Tag: settingsView_appAppearanceDidChange
    private func postAppAppearanceDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.appAppearanceDidChange,
            object: self
        )
    }
}

/// A mini browser window rendered in the given appearance, with a label under it.
private struct AppearanceCard: View {
    let appearance: AppAppearance
    let isSelected: Bool
    let select: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: select) {
            VStack(spacing: 12) {
                preview
                    .frame(height: 118)
                    .padding(4)
                    .overlay {
                        RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(isSelected ? Color.comfyBlue : .clear, lineWidth: 2.5)
                    }
                    .scaleEffect(isHovering && !isSelected ? 1.03 : 1)
                    .shadow(color: .black.opacity(isSelected ? 0.18 : 0.08), radius: isSelected ? 12 : 6, y: 4)

                HStack(spacing: 6) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : appearance.symbolName)
                        .contentTransition(.symbolEffect(.replace))
                        .foregroundStyle(isSelected ? Color.comfyBlue : .secondary)
                    Text(appearance.rawValue)
                        .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.spring(duration: 0.3)) { isHovering = hovering }
        }
        .animation(.spring(duration: 0.4, bounce: 0.3), value: isSelected)
    }

    @ViewBuilder
    private var preview: some View {
        switch appearance {
        case .light:
            MiniBrowserWindow().environment(\.colorScheme, .light)
        case .dark:
            MiniBrowserWindow().environment(\.colorScheme, .dark)
        case .system:
            // Light on the top-left, dark on the bottom-right, split on the diagonal.
            ZStack {
                MiniBrowserWindow().environment(\.colorScheme, .light)
                MiniBrowserWindow().environment(\.colorScheme, .dark)
                    .mask(DiagonalHalf())
            }
        }
    }
}

/// The bottom-right triangle of its rect.
private struct DiagonalHalf: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}
