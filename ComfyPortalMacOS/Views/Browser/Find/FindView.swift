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
        HStack(spacing: 4) {
            FindSearchTextField(
                searchText: $tab.findInScreenText,
                isFocused: $isTextFieldFocused,
                secondaryColor: secondaryColor,
                currentMatch: currentMatch,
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

            Color.clear
                .frame(width: 2)

            FindNavigatorButtons(
                tab: tab,
                secondaryColor: secondaryColor,
                backgroundColor: backgroundColor,
                searchText: $tab.findInScreenText,
                matchCount: $matchCount,
                onUpdateCurrentMatch: {
                    updateMatchCount()
                })

            Color.clear
                .frame(width: 2)

            FindCloseButton(tab: tab, secondaryColor: secondaryColor)

            Color.clear
                .frame(width: 4)

        }
        .frame(width: 350, height: 35)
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
        switch colorScheme {
        case .light:
            AnyShapeStyle(Color.white)
        case .dark:
            AnyShapeStyle(.windowBackground)
        @unknown default:
            AnyShapeStyle(Color.white)
        }
    }

    private var secondaryColor: Color {
        switch colorScheme {
        case .light:
            Color.gray
        case .dark:
            Color.gray
        @unknown default:
            Color.gray
        }
    }

    private var backgroundView: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(backgroundColor)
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
            tab.findController?.highlight(newValue) {
                guard tab.findInScreenText == newValue else { return }
                updateMatchCount()
            }
        } else {
            tab.findController?.clearMatches()
            matchCount = 0
            currentMatch = 0
        }
    }

    private func updateMatchCount() {
        let query = tab.findInScreenText
        tab.findController?.getMatchInfo { current, total in
            DispatchQueue.main.async {
                guard tab.findInScreenText == query, !query.isEmpty else { return }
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
            .background {
                if isHovering {
                    Circle()
                        .foregroundStyle(.secondary.opacity(0.2))
                }
            }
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
}

#Preview {

    @Previewable @State var tab = WebViewModel(
        services: WebViewModelServices(
            networkFilteringService: NetworkFilteringService(),
            popupFilteringService: PopupFilteringService(),
            searchCoordinator: SearchCoordinator()
        ),
        profile: .init(id: UUID(), name: "Default", isDefault: true)
    )

    ZStack {
        Color.black.ignoresSafeArea()
        VStack {
            FindView(
                tab: tab,
            )
            .environment(\.colorScheme, .light)

            FindView(
                tab: tab,
            )
            .environment(\.colorScheme, .dark)
        }
    }
}
