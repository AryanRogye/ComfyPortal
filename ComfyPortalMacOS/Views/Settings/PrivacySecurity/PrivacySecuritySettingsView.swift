//
//  PrivacySecuritySettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI
import LocalAuthentication
import Defaults

struct PrivacySecuritySettingsView: View {

    @Environment(AnalyticsManager.self) private var analyticsManager
    @Environment(TabManager.self) private var tabManager

    @Default(.enablePopupBlocking)
    private var enablePopupBlocking

    @Default(.enableNetworkBlocking)
    private var enableNetworkBlocking

    @State private var manager: (any PortalPasskeyManager)?
    @State private var authorization: PortalPasskeyState = .notDetermined
    @State private var isBitwardenInstalled = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var analyticsManager = analyticsManager
        @Bindable var searchCoordinator = tabManager.services.searchCoordinator
        Form {
            Section {
                Toggle("Block Popups", isOn: $enablePopupBlocking)
                    .toggleStyle(.switch)
                Toggle("Enable Network Blocking", isOn: $enableNetworkBlocking)
                    .toggleStyle(.switch)
            }
            Section("Passkeys") {
                LabeledContent {
                    if authorization == .authorized {
                        Label("Enabled", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else if authorization == .denied {
                        Text("Access Denied")
                            .foregroundStyle(.secondary)
                    } else if let manager {
                        Button("Enable Passkeys") {
                            manager.requestAuthorization(forPublicKeyCredentials: { state in
                                Task { @MainActor in authorization = state }
                            })
                        }
                    } else {
                        Text("Unavailable")
                    }
                } label: {
                    Text("Use macOS Passkeys")
                    Text("Sign in to websites with Touch ID or your Mac password.")
                }
                if isBitwardenInstalled {
                    BitwardenPasskeyHelp()
                }
            }
            .task(id: scenePhase) {
                if manager == nil {
                    manager = loadPortalPasskeyManager()
                }
                authorization = manager?.authorizationStateForPlatformCredentials ?? .notDetermined
                let installed = await WebExtensionDiscovery.installedExtensions()
                isBitwardenInstalled = installed.contains { $0.bundleIdentifier == BitwardenPasskeyHelp.bundleIdentifier }
            }
            Section {

                /// This is a global config, even though tabManager's searchCoordinator rotates
                /// its main config for searchSuggestions is global
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Allow Search Suggestions To Use Google")
                        Spacer()
                        Toggle("", isOn: $searchCoordinator.searchSuggestionsUseGoogle)
                    }
                    Text("""
                    Private browsing will never use google to provide search suggestions
                    """)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
            Section {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Share Anonymous Usage Statistics")

                        Spacer()

                        Toggle("", isOn: $analyticsManager.analyticsEnabled)
                            .toggleStyle(.switch)
                    }
                    Text("""
                        Help me see whether ComfyPortal is actually being used. If enabled, it sends the message below to count weekly active installs. No browsing history, search queries, or persistent IDs are collected.. As a solo dev, this helps a ton.
                        """)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Divider()

                    VStack(alignment: .leading) {
                        Text(makeStyledUsageInfo())
                            .fontDesign(.monospaced)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(.quaternary, in: .rect(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 8) {
                        Label(
                            "IP addresses are used for rate limiting, not stored in the analytics database.",
                            systemImage: "shield.lefthalf.filled"
                        )

                        Label(
                            "Random tokens rotate every week.",
                            systemImage: "arrow.trianglehead.clockwise.rotate.90"
                        )

                        Label(
                            "Tokens are deleted after aggregation. Only counts remain.",
                            systemImage: "trash"
                        )
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    /// TODO: Add a link to the open source code for this
                }
            }
        }
        .formStyle(.grouped)
        .onChange(of: enablePopupBlocking) {
            postEnablePopupBlockingDidChange()
        }
        .onChange(of: enableNetworkBlocking) {
            postEnableNetworkBlockingDidChange()
        }
    }

    /// - Tag: settingsView_desktopModeDidChange
    private func postEnablePopupBlockingDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.enablePopupBlockingDidChange,
            object: self
        )
    }

    /// - Tag: settingsView_customUserAgentDidChange
    private func postEnableNetworkBlockingDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.enableNetworkBlockingDidChange,
            object: self
        )
    }

    private func makeStyledUsageInfo() -> AttributedString {
        var string = AttributedString("""
        {
          "token": "Random weekly UUID",
          "week": "2026-W50"
        }
        """)

        if let openBracket = string.range(of: "{") {
            string[openBracket].foregroundColor = .white
        }
        if let closeBracket = string.range(of: "}") {
            string[closeBracket].foregroundColor = .white
        }
        if let tokenKey = string.range(of: #""token""#) {
            string[tokenKey].foregroundColor = Color(hex: "#FFFF00")!
        }
        if let weekKey = string.range(of: #""week""#) {
            string[weekKey].foregroundColor = Color(hex: "#FFFF00")!
        }
        if let tokenContent = string.range(of: #""Random weekly UUID""#) {
            string[tokenContent].foregroundColor = Color(hex: "#10B800")!
        }
        if let weekContent = string.range(of: #""2026-W50""#) {
            string[weekContent].foregroundColor = Color(hex: "#10B800")!
        }
        if let colonContent = string.range(of: ":") {
            string[colonContent].foregroundColor = .white
        }


        return string
    }

}

struct BitwardenPasskeyHelp: View {
    static let bundleIdentifier = "com.bitwarden.desktop.safari"
    @State private var showingInstructions = false

    var body: some View {
        LabeledContent {
            Button("Show Instructions...") {
                showingInstructions = true
            }
        } label: {
            Text("Using Bitwarden?")
            Text("Bitwarden can handle passkey requests before the macOS prompt appears.")
        }
        .sheet(isPresented: $showingInstructions) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Use macOS Passkeys with Bitwarden")
                    .font(.title2.bold())
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("1. Open the Bitwarden extension and go to **Settings** > **Notifications**.")
                        Image("BitwardenNotification")
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 320)
                            .clipShape(.rect(cornerRadius: 8))
                            .accessibilityHidden(true)
                        Text("2. Turn off **Ask to save and use passkeys**.")
                        Image("AskToSaveAndUsePasskeys")
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 320)
                            .clipShape(.rect(cornerRadius: 8))
                            .accessibilityHidden(true)
                        Text("3. Reload the website and sign in with your passkey.")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button("Done") { showingInstructions = false }
                    .keyboardShortcut(.defaultAction)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(20)
            .frame(width: 460, height: 570)
        }
    }
}

#Preview {
    PrivacySecuritySettingsView()
        .frame(width: 500, height: 500)
}
