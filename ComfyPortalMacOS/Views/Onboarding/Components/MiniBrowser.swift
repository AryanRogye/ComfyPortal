//
//  MiniBrowser.swift
//  ComfyPortalOnboardingUITest
//

import SwiftUI

/// Colors for the little browser drawings, taken from the main app's
/// `Constants.Theme` so the previews look like the real window.
struct MiniTheme {
    let scheme: ColorScheme
    var isPrivate = false

    var window: Color {
        switch (scheme == .dark, isPrivate) {
        case (true, false): Color(white: 0.086)
        case (true, true): Color(red: 0.24, green: 0.12, blue: 0.12)
        case (false, false): Color(white: 0.88)
        case (false, true): Color(red: 0.82, green: 0.78, blue: 0.80)
        }
    }

    var activeTab: Color {
        scheme == .dark ? Color(white: 0.23) : Color(white: 0.99)
    }

    var inactiveTab: Color {
        scheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.05)
    }

    var pinned: Color {
        scheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.05)
    }

    var stroke: Color {
        scheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.10)
    }

    var page: Color {
        scheme == .dark ? Color(white: 0.13) : Color.white
    }

    var ink: Color {
        scheme == .dark ? Color.white.opacity(0.16) : Color.black.opacity(0.10)
    }
}

/// Red, yellow, green.
struct TrafficLights: View {
    var size: CGFloat = 6

    var body: some View {
        HStack(spacing: size * 0.7) {
            Circle().fill(Color(red: 1.0, green: 0.37, blue: 0.34))
            Circle().fill(Color(red: 1.0, green: 0.74, blue: 0.18))
            Circle().fill(Color(red: 0.16, green: 0.78, blue: 0.25))
        }
        .frame(height: size)
        .fixedSize()
    }
}

/// Placeholder "web page": a hero block and a few lines of text.
struct MiniPage: View {
    let theme: MiniTheme
    var accent: Color = Color(red: 0.55, green: 0.75, blue: 0.98)
    var lineCount = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            RoundedRectangle(cornerRadius: 4)
                .fill(accent.gradient.opacity(0.75))
                .frame(height: 26)
            ForEach(0..<lineCount, id: \.self) { index in
                Capsule()
                    .fill(theme.ink)
                    .frame(height: 4)
                    .frame(maxWidth: index == lineCount - 1 ? 50 : .infinity, alignment: .leading)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(theme.page, in: .rect(cornerRadius: 6))
    }
}

/// A static browser window drawn at any size.
/// Reads the color scheme from the environment, so wrap it in
/// `.environment(\.colorScheme, .dark)` to preview dark mode.
struct MiniBrowserWindow: View {
    @Environment(\.colorScheme) private var colorScheme
    var isPrivate = false

    var body: some View {
        let theme = MiniTheme(scheme: colorScheme, isPrivate: isPrivate)
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                TrafficLights(size: 5)
                    .padding(.trailing, 4)
                RoundedRectangle(cornerRadius: 3).fill(theme.pinned).frame(width: 12, height: 12)
                RoundedRectangle(cornerRadius: 3).fill(theme.pinned).frame(width: 12, height: 12)
                RoundedRectangle(cornerRadius: 4)
                    .fill(theme.activeTab)
                    .frame(height: 13)
                    .shadow(color: .black.opacity(0.12), radius: 1, y: 0.5)
                RoundedRectangle(cornerRadius: 4)
                    .fill(theme.inactiveTab)
                    .frame(height: 13)
            }
            MiniPage(
                theme: theme,
                accent: isPrivate ? Color(red: 0.95, green: 0.35, blue: 0.38) : Color(red: 0.55, green: 0.75, blue: 0.98),
                lineCount: 3
            )
        }
        .padding(7)
        .background(theme.window, in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(theme.stroke, lineWidth: 0.5))
    }
}
