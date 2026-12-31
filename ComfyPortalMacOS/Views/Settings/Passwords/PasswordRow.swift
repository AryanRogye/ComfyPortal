//
//  PasswordRow.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/10/26.
//

import SwiftUI

struct PasswordRow: View {

    let passInfo: UserWebsitePassword
    let deleteAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {

            PasswordHostView(passInfo: passInfo, deleteAction: deleteAction)

            Divider()

            UserNamePasswordView(passInfo: passInfo)

            Divider()

            PasswordPasswordView(passInfo: passInfo)

        }
        .padding(.horizontal, 8)
        .padding(8)

    }
}

private struct PasswordHostView: View {

    let passInfo: UserWebsitePassword
    let deleteAction: () -> Void

    var body: some View {
        HStack(alignment: .center) {
            Text(passInfo.host)
                .font(
                    .system(
                        size: 14,
                        weight: .bold,
                        design: .rounded
                    )
                )

            Spacer()

            Button(action: deleteAction) {
                Image(systemName: "trash")
                    .resizable()
                    .frame(width: 12, height: 12)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
    }
}

private struct UserNamePasswordView: View {

    let passInfo: UserWebsitePassword

    var body: some View {
        HStack(alignment: .center) {
            Text("User Name")
                .font(
                    .system(
                        size: 12,
                        weight: .semibold
                    )
                )
                .foregroundStyle(.primary)

            Spacer()
            Text(passInfo.username ?? "No Username")
                .foregroundStyle(.secondary)
                .font(
                    .system(
                        size: 12,
                        weight: .semibold
                    )
                )
        }

    }
}

private struct PasswordPasswordView: View {

    let passInfo: UserWebsitePassword
    var hiddenPassword: String {
        String(repeating: "*", count: passInfo.protectedPassword.count)
    }

    @State private var isHoveringOverPassword: Bool = false

    var body: some View {
        HStack(alignment: .center) {
            Text("Password")
                .font(
                    .system(
                        size: 12,
                        weight: .semibold
                    )
                )
            Spacer()

            Button {
                guard isHoveringOverPassword else { return }

                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(
                    passInfo.protectedPassword,
                    forType: .string
                )
            } label: {
                Text(isHoveringOverPassword ? passInfo.protectedPassword : hiddenPassword)
                    .foregroundStyle(.secondary)
                    .font(
                        .system(
                            size: 12,
                            weight: .semibold
                        )
                    )
                    .padding(4)
                    .contentShape(.rect)
                    .onHover {
                        isHoveringOverPassword = $0
                    }
            }
            .buttonStyle(.plain)
        }
    }
}
