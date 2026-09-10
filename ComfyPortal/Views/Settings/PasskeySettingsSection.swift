//
//  PasskeySettingsSection.swift
//  ComfyPortal
//

import AuthenticationServices
import SwiftUI

struct PasskeySettingsSection: View {
    let passkeyService: PasskeyService

    private var status: LocalizedStringResource {
        guard passkeyService.hasConfiguredPasskeys else {
            return "Not Configured"
        }

        switch passkeyService.authorizationState {
        case .authorized:
            return "Enabled"
        case .denied:
            return "Denied"
        case .notDetermined:
            return "Permission Required"
        @unknown default:
            return "Unknown"
        }
    }

    var body: some View {
        Section {
            LabeledContent("Passkeys") {
                Text(status)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            if !passkeyService.hasConfiguredPasskeys {
                Text("Set up passkeys in Passwords, then return here to allow access.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else if passkeyService.authorizationState == .notDetermined {
                Button {
                    Task {
                        await passkeyService.requestAuthorization()
                    }
                } label: {
                    HStack {
                        Text("Allow Passkey Access")
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        if passkeyService.isRequestingAuthorization {
                            Spacer()
                            ProgressView()
                                .controlSize(.small)
                        }
                    }
                }
                .disabled(passkeyService.isRequestingAuthorization)
            } else if passkeyService.authorizationState == .denied {
                Text("Passkey access is denied. You can change this permission in Settings.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Label("Passwords & Passkeys", systemImage: "person.badge.key")
        }
    }
}
