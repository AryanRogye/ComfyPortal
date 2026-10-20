//
//  FindView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/14/26.
//

import SwiftUI

struct FindView: View {

    @Environment(\.colorScheme) var colorScheme
    @Bindable var tab: WebViewModel

    @State private var matchCount = 0
    @State private var currentMatch = 0
    @FocusState private var isTextFieldFocused: Bool

    var body: some View {
        HStack(spacing: 12) {
            FindSearchTextField(
                searchText: $tab.findInScreenText,
                isFocused: $isTextFieldFocused,
                secondaryColor: secondaryColor,
                matchCount: matchCount,
                onSearchTextChange: handleSearchTextChange,
                onSubmit: handleSearchSubmit,
                onEscape: handleEscapeKey,
                onPreviousMatch: {
                    tab.findController?.previousMatch()
                    updateMatchCount()
                },
                onNextMatch: {
                    tab.findController?.nextMatch()
                    updateMatchCount()
                }
            )
            FindMatchCounter(
                secondaryColor: secondaryColor,
                backgroundColor: backgroundColor,
                searchText: tab.findInScreenText,
                matchCount: matchCount,
                currentMatch: currentMatch
            )

            FindNavigatorButtons(
                tab: tab,
                secondaryColor: secondaryColor,
                backgroundColor: backgroundColor,
                searchText: $tab.findInScreenText,
                matchCount: $matchCount,
                onUpdateCurrentMatch: {
                    updateMatchCount()
                })

            FindCloseButton(tab: tab)
        }
        .padding(8)
        .background(backgroundView)
        .shadow(
            color: .black.opacity(0.15),
            radius: 12,
            x: 0,
            y: 4
        )
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                requestTextFieldFocus()
            }
        }
        .zIndex(1000)
        .onChange(of: tab.findFocusRequestID) {
            requestTextFieldFocus()
        }
    }

    private func requestTextFieldFocus() {
        isTextFieldFocused = false
        DispatchQueue.main.async {
            guard tab.isFindOnPageShown else { return }
            isTextFieldFocused = true
        }
    }

    private var backgroundColor: AnyShapeStyle {
        if let dominantColorInPage = tab.dominantColorInPage {
            AnyShapeStyle(Color(nsColor: dominantColorInPage))
        } else {
            AnyShapeStyle(.ultraThinMaterial)
        }
    }

    private var secondaryColor: Color {
        tab.iconColor ?? .white
    }

    private var backgroundView: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(backgroundColor)
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.black.opacity(0.6))
            )
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(secondaryColor.opacity(0.5), lineWidth: 1)
            }
    }


    private func handleSearchSubmit() {
        if !tab.findInScreenText.isEmpty {
            tab.findController?.nextMatch()
            updateMatchCount()
        }
    }

    private func handleEscapeKey() {
        tab.findController?.clearMatches()
        tab.deactivateFindOnPage()
    }

    private func handleSearchTextChange(_ newValue: String) {
        if !newValue.isEmpty {
            tab.findController?.highlight(newValue)
            updateMatchCount()
        } else {
            tab.findController?.clearMatches()
            matchCount = 0
            currentMatch = 0
        }
    }

    private func updateMatchCount() {
        tab.findController?.getMatchInfo { current, total in
            DispatchQueue.main.async {
                self.currentMatch = current
                self.matchCount = total
            }
        }
    }
}


struct EnhancedFindButtonStyle: ButtonStyle {
    let colorScheme: ColorScheme
    let isEnabled: Bool
    @State private var isHovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(buttonForegroundColor(configuration))
            .background(buttonBackgroundColor(configuration))
            .cornerRadius(4)
            .scaleEffect(configuration.isPressed && isEnabled ? 0.95 : 1.0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.15), value: isHovering)
            .onHover { hovering in
                if isEnabled {
                    isHovering = hovering
                }
            }
    }

    private func buttonForegroundColor(_ configuration: Configuration) -> Color {
        if !isEnabled {
            return colorScheme == .dark ? .white.opacity(0.3) : .black.opacity(0.3)
        } else if configuration.isPressed {
            return colorScheme == .dark ? .white : .black
        } else if isHovering {
            return colorScheme == .dark ? .white.opacity(0.9) : .black.opacity(0.8)
        } else {
            return colorScheme == .dark ? .white.opacity(0.7) : .black.opacity(0.6)
        }
    }

    private func buttonBackgroundColor(_ configuration: Configuration) -> Color {
        if !isEnabled {
            return Color.clear
        } else if configuration.isPressed {
            return colorScheme == .dark ? Color.white.opacity(0.2) : Color.black.opacity(0.1)
        } else if isHovering {
            return colorScheme == .dark ? Color.white.opacity(0.1) : Color.black.opacity(0.05)
        } else {
            return Color.clear
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        FindView(
            tab: WebViewModel(services: WebViewModelServices(
                networkFilteringService: NetworkFilteringService(),
                popupFilteringService: PopupFilteringService(),
                searchCoordinator: SearchCoordinator()
            )),
        )
    }
}
