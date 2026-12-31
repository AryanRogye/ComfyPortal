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
        @Bindable var passwordManager = passwordManager
        ScrollView {
            Form {
                Section {
                    Toggle("Password Manager", isOn: $passwordManager.enablePasswordManager)
                        .toggleStyle(.switch)
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .center)
                }

                Section {
                    if isAuthenticated {
                        passwordView
                    } else {
                        lockedView
                    }
                }
            }
            .formStyle(.grouped)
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

    @ViewBuilder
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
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

#Preview {
    PasswordSettings()
        .environment(PasswordManager())
        .environment(AnalyticsManager())
        .environment(TabManager())
}
