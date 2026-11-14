//
//  AppAppearanceSettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/13/26.
//

import SwiftUI

struct AppAppearanceSettingsView: View {

    @Environment(DefaultsManager.self) var defaultsManager
    @Environment(\.colorScheme) var colorScheme
    @ObservedObject var appearance = AppAppearanceManager.shared

    private var lightImage: Image {
        if defaultsManager.isInactiveTabBackgroundVisible {
            Image("TabActiveComfyPortalLight")
        } else {
            Image("TabInactiveComfyPortalLight")
        }
    }
    private var darkImage: Image {
        if defaultsManager.isInactiveTabBackgroundVisible {
            Image("TabActiveComfyPortalDark")
        } else {
            Image("TabInactiveComfyPortalDark")
        }
    }
    private var systemImage: Image {
        if defaultsManager.isInactiveTabBackgroundVisible {
            Image("TabActiveComfyPortalSystem")
        } else {
            Image("TabInactiveComfyPortalSystem")
        }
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
            Text("App Appearance")
                .font(
                    .system(
                        size: 13,
                        weight: .semibold
                    )
                )
                .foregroundStyle(.secondary)

            HStack {
                Button {
                    appearance.appearance = .light
                    postAppAppearanceDidChange()
                } label: {
                    lightImage
                        .resizable()
                        .scaledToFit()
                        .frame(width: imageWidth, height: imageHeight)
                        .clipShape(.rect(cornerRadius: 12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(
                                    appearance.appearance == .light
                                    ? Color.accentColor
                                    : .clear,
                                    lineWidth: 3
                                )
                        }
                }
                .buttonStyle(AppearanceImageButton())

                Button {
                    appearance.appearance = .dark
                    postAppAppearanceDidChange()
                } label: {
                    darkImage
                        .resizable()
                        .scaledToFit()
                        .frame(width: imageWidth, height: imageHeight)
                        .clipShape(.rect(cornerRadius: 12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(
                                    appearance.appearance == .dark
                                    ? Color.accentColor
                                    : .clear,
                                    lineWidth: 3
                                )
                        }
                }
                .buttonStyle(AppearanceImageButton())

                Button {
                    appearance.appearance = .system
                    postAppAppearanceDidChange()
                } label: {
                    systemImage
                        .resizable()
                        .scaledToFit()
                        .frame(width: imageWidth, height: imageHeight)
                        .clipShape(.rect(cornerRadius: 12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(
                                    appearance.appearance == .system
                                    ? Color.accentColor
                                    : .clear,
                                    lineWidth: 3
                                )
                        }
                }
                .buttonStyle(AppearanceImageButton())
            }
            .animation(.smooth(duration: 0.2), value: defaultsManager.isInactiveTabBackgroundVisible)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }


    /// - Tag: settingsView_appAppearanceDidChange
    private func postAppAppearanceDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.appAppearanceDidChange,
            object: self
        )
    }
}
