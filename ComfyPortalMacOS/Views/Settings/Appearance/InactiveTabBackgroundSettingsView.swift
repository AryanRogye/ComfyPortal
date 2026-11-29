//
//  InactiveTabBackgroundSettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/13/26.
//

import SwiftUI

struct InactiveTabBackgroundSettingsView: View {

    @Environment(DefaultsManager.self) var defaultsManager
    @Environment(\.colorScheme) var colorScheme

    private var inactiveTabBackgroundDisabled: Image {
        Constants.Theme(colorScheme).inactiveTabBackgroundDisabled
    }
    private var inactiveTabBackgroundEnabled: Image {
        Constants.Theme(colorScheme).inactiveTabBackgroundEnabled
    }

    private var scale: CGFloat {
        6.5
    }

    private var imageWidth: CGFloat {
        1672 / scale
    }

    private var imageHeight: CGFloat {
        941 / scale
    }

    var body: some View {
        @Bindable var defaultsManager = defaultsManager
        VStack(alignment: .leading) {
            Text("Inactive Tab Background Style")
                .font(
                    .system(
                        size: 13,
                        weight: .semibold
                    )
                )
                .foregroundStyle(.secondary)

            imageView

            if defaultsManager.isInactiveTabBackgroundVisible {
                opacityControlRow(
                    title: "Light Mode Border",
                    value: $defaultsManager.lightModeTabBorderOpacity,
                    previewBackground: .white
                )

                opacityControlRow(
                    title: "Dark Mode Border",
                    value: $defaultsManager.darkModeTabBorderOpacity,
                    previewBackground: .black
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func opacityControlRow(
        title: String,
        value: Binding<CGFloat>,
        previewBackground: Color
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(title)
                    Spacer()
                    Text(value.wrappedValue, format: .percent.precision(.fractionLength(0)))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)

                Slider(value: value, in: 0...1, step: 0.1)
            }

            BorderPreviewView(
                background: previewBackground,
                opacity: value.wrappedValue
            )
        }
    }

    private var imageView: some View {
        HStack {
            Button {
                defaultsManager.isInactiveTabBackgroundVisible = false
            } label: {
                inactiveTabBackgroundDisabled
                    .resizable()
                    .scaledToFit()
                    .frame(width: imageWidth, height: imageHeight)
                    .clipShape(.rect(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(
                                defaultsManager.isInactiveTabBackgroundVisible == false
                                ? Color.accentColor
                                : .clear,
                                lineWidth: 3
                            )
                    }
            }
            .buttonStyle(AppearanceImageButton())

            Button {
                defaultsManager.isInactiveTabBackgroundVisible = true
            } label: {
                inactiveTabBackgroundEnabled
                    .resizable()
                    .scaledToFit()
                    .frame(width: imageWidth, height: imageHeight)
                    .clipShape(.rect(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(
                                defaultsManager.isInactiveTabBackgroundVisible == false
                                ? .clear
                                : Color.accentColor,
                                lineWidth: 3
                            )
                    }
            }
            .buttonStyle(AppearanceImageButton())
        }
        .animation(.smooth(duration: 0.2), value: defaultsManager.isInactiveTabBackgroundVisible)

    }
}

private struct BorderPreviewView: View {

    let background: Color
    let opacity: CGFloat
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        RoundedRectangle(cornerRadius: 14)
            .stroke(.gray.opacity(opacity), lineWidth: 1)
            .frame(width: 170, height: 40)
            .padding(10)
            .background(background, in: .rect(cornerRadius: 20))
    }
}
