//
//  QuitView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/14/26.
//

import SwiftUI

struct QuitView: View {

    @Environment(\.colorScheme) private var colorScheme

    private var theme: Constants.Theme {
        Constants.Theme(colorScheme)
    }

    @Bindable var comfyPortalVM: ComfyPortalViewModel
    @Bindable var defaultsManager: DefaultsManager

    @State private var monitor: Any?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 48, height: 48)
            }
            .padding(2)
            .background(.windowBackground)
            .cornerRadius(12)
            .padding(.bottom, 16)


            Text("Are you sure you want to quit ComfyPortal?")
                .font(
                    .system(
                        size: 19,
                        weight: .semibold,
                    )
                )
                .foregroundStyle(.primary)

            Text("You may lose unsaved work in your tabs.")
                .font(
                    .system(
                        size: 13,
                        weight: .medium
                    )
                )
                .foregroundColor(.secondary.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)

            Spacer()

            HStack {
                Button {
                    defaultsManager.warnBeforeQuitting = false
                    comfyPortalVM.quitApp()
                } label: {
                    HStack {
                        Text("Always quit")
                            .font(
                                .system(
                                    size: 12,
                                    weight: .regular
                                )
                            )
                            .foregroundStyle(.primary)
                    }
                    .padding(.horizontal)
                    .frame(height: 30)
                    .background {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(theme.quitSecondaryColor)
                    }
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button {
                    comfyPortalVM.cancelQuit()
                } label: {
                    HStack {
                        Text("Cancel")
                            .font(
                                .system(
                                    size: 12,
                                    weight: .semibold
                                )
                            )
                            .foregroundStyle(.primary)

                        Text("ESC")
                            .font(.system(size: 8, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary.opacity(0.7))
                            .frame(width: 25, height: 18, alignment: .center)
                            .background {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(.tertiary.opacity(0.08))
                            }
                            .overlay {
                                RoundedRectangle(cornerRadius: 4)
                                    .strokeBorder(.tertiary.opacity(0.15), lineWidth: 0.5)
                            }
                    }
                    .padding(.horizontal)
                    .frame(height: 30)
                    .background {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(theme.quitSecondaryColor)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)


                Button {
                    comfyPortalVM.quitApp()
                } label: {
                    HStack(spacing: 8) {
                        Text("Quit")
                            .font(
                                .system(
                                    size: 12,
                                    weight: .regular
                                )
                            )
                            .foregroundStyle(.white)

                        Text("↩")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary.opacity(0.9))
                            .padding(.top, 4)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(.red)
                    }
                    .frame(height: 18)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding()
        .frame(width: 500, height: 200, alignment: .topLeading)
        .background {
            RoundedRectangle(cornerRadius: 18)
                .fill(.windowBackground)
                .shadow(
                    color: .black.opacity(0.8),
                    radius: 12,
                    y: 4
                )
        }
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(
                    Color.primary.opacity(0.1)
                )
        }
        .onAppear {
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in
                if e.keyCode == 53 {
                    comfyPortalVM.cancelQuit()
                }
                if e.keyCode == 36 || e.keyCode == 76 {
                    comfyPortalVM.quitApp()
                }
                return e
            }
        }
        .onDisappear {
            if let monitor {
                NSEvent.removeMonitor(monitor)
            }
        }
    }
}

#Preview {
    VStack {
        QuitView(comfyPortalVM: ComfyPortalViewModel(), defaultsManager: DefaultsManager())
    }
    .frame(width: 550, height: 250)
    .background(.white)
}
