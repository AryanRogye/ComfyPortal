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
            Section {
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

#Preview {
    PrivacySecuritySettingsView()
        .frame(width: 500, height: 500)
}
