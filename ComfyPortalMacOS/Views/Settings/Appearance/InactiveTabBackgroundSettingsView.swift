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
        VStack(alignment: .leading) {
            Text("Inactive Tab Background Style")
                .font(
                    .system(
                        size: 13,
                        weight: .semibold
                    )
                )
                .foregroundStyle(.secondary)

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
                .buttonStyle(SettingImageButton())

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
                .buttonStyle(SettingImageButton())
            }
            .animation(.smooth(duration: 0.2), value: defaultsManager.isInactiveTabBackgroundVisible)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SettingImageButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.smooth(duration: 0.2), value: configuration.isPressed)
    }
}
