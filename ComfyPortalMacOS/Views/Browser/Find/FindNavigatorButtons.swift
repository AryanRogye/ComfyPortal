//
//  FindNavigatorButtons.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/14/26.
//

import SwiftUI

struct FindNavigatorButtons: View {

    @Environment(\.colorScheme) var colorScheme
    @Bindable var tab: WebViewModel
    let secondaryColor: Color
    let backgroundColor: AnyShapeStyle
    @Binding var searchText: String
    @Binding var matchCount: Int
    let onUpdateCurrentMatch: () -> Void

    var body: some View {
        HStack(spacing: 2) {
            previousButton
            buttonSeparator
            nextButton
        }
        .background(navigationButtonsBackground)
    }

    private var navigationButtonsBackground: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(backgroundColor.opacity(0.1))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(backgroundColor.opacity(0.2), lineWidth: 1)
            )
    }

    private var previousButton: some View {
        Button(action: {
            Task { @MainActor in
                tab.findController?.previousMatch()
                onUpdateCurrentMatch()
            }
        }) {
            Image(systemName: "chevron.up")
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 28, height: 28)
                .foregroundStyle(secondaryColor.opacity(0.4))
        }
        .disabled(searchText.isEmpty || matchCount == 0)
        .buttonStyle(
            EnhancedFindButtonStyle(
                colorScheme: colorScheme,
                isEnabled: !(searchText.isEmpty || matchCount == 0)
            )
        )
    }

    private var nextButton: some View {
        Button(action: {
            Task { @MainActor in
                tab.findController?.nextMatch()
                onUpdateCurrentMatch()
            }
        }) {
            Image(systemName: "chevron.down")
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 28, height: 28)
                .foregroundStyle(secondaryColor.opacity(0.4))
        }
        .disabled(searchText.isEmpty || matchCount == 0)
        .buttonStyle(
            EnhancedFindButtonStyle(
                colorScheme: colorScheme,
                isEnabled: !(searchText.isEmpty || matchCount == 0)
            )
        )
    }

    private var buttonSeparator: some View {
        Rectangle()
            .fill(Color.gray.opacity(0.3))
            .frame(width: 1, height: 20)
    }

}
