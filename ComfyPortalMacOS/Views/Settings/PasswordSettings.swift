//
//  PasswordSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/10/26.
//

import SwiftUI
import LocalAuthentication

struct PasswordSettings: View {

    @Environment(PasswordManager.self) var passwordManager
    @State private var isAuthenticated = false
    @State private var passwords: [UserWebsitePassword] = []

    @State private var error: String?
    @State private var showError: Bool = false

    var body: some View {
        ScrollView {
            Form {
                if isAuthenticated {
                    passwordView
                } else {
                    lockedView
                }
            }
        }
        .onDisappear {
            isAuthenticated = false
        }
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
    }

    private var lockedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.shield")
                .font(.system(size: 64))

            Text("Passwords")
                .font(.title.bold())

            Text("Touch ID or enter your password to continue.")
                .foregroundStyle(.secondary)

            Button("Use Password...") {
                authenticate()
            }
            .frame(width: 250)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func authenticate() {
        let context = LAContext()

        Task {
            do {
                let success = try await context.evaluatePolicy(
                    .deviceOwnerAuthentication,
                    localizedReason: "Unlock App"
                )

                if success {
                    isAuthenticated = true
                }

                passwords = passwordManager.loadAllCredentials()
            } catch {
                self.error = error.localizedDescription
                self.showError = true
            }
        }
    }

    private var passwordView: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(passwords, id: \.self) { passInfo in
                PasswordRow(
                    passInfo: passInfo,
                    deleteAction: {
                        let status = passwordManager.delete(
                            host: passInfo.host,
                            account: passInfo.username ?? ""
                        )

                        if status == errSecSuccess {
                            withAnimation(.smooth) {
                                passwords.removeAll {
                                    $0.host == passInfo.host &&
                                    ($0.username ?? "") == (passInfo.username ?? "")
                                }
                            }
                        }
                    }
                )
            }
        }
        .padding(.horizontal)
        .padding(.top)
    }
}

struct PasswordRow: View {

    let passInfo: UserWebsitePassword
    let deleteAction: () -> Void

    var hiddenPassword: String {
        String(repeating: "*", count: passInfo.protectedPassword.count)
    }

    @State private var isHoveringOverPassword: Bool = false

    var body: some View {
        VStack(alignment: .leading) {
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
            Divider()
            HStack(alignment: .center) {
                Text("User Name")
                    .font(
                        .system(
                            size: 12,
                            weight: .medium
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
            Divider()
            HStack(alignment: .center) {
                Text("Password")
                    .font(
                        .system(
                            size: 12,
                            weight: .medium
                        )
                    )
                Spacer()

                Text(isHoveringOverPassword ? passInfo.protectedPassword : hiddenPassword)
                    .foregroundStyle(.secondary)
                    .font(
                        .system(
                            size: 12,
                            weight: .semibold
                        )
                    )
                    .padding(4)
                    .background {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(.gray.opacity(
                                isHoveringOverPassword ? 0.1 : 0.4
                            ))
                            .overlay {
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(
                                        .gray.opacity(0.4)
                                    )
                            }
                    }
                    .onHover {
                        isHoveringOverPassword = $0
                    }
            }
        }
        .padding(.horizontal, 8)
        .padding(8)

    }
}

#Preview {
    PrivacySecuritySettingsView()
        .environment(PasswordManager())
}
