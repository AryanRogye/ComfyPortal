//
//  GeneralSettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI
import Defaults

struct GeneralSettingsView: View {
    var body: some View {
        ScrollView {
            Form {
                VStack(alignment: .leading, spacing: 8) {
                    /// Search Engine
                    SearchEngineGeneralSettings()

                    /// Desktop Mode
                    DesktopModeGeneralSettings()

                    /// User Agent
                    UserAgentGeneralSettings()

                    /// Retry Related
                    AutoRetryGeneralSettings()

                }
                .padding(.horizontal)
                .padding(.top)
            }
        }
    }
}

// MARK: - Search Engine
private struct SearchEngineGeneralSettings: View {

    @Default(.searchEngine)
    private var searchEngine

    var body: some View {
        HStack(alignment: .top) {

            Spacer()

            Picker("Search Engine:", selection: $searchEngine) {
                ForEach(SearchEngine.allCases, id: \.self) { engine in
                    Text(engine.rawValue).tag(engine)
                }
            }
            .pickerStyle(.radioGroup)
            .onChange(of: searchEngine) {
                postSearchEngineDidChange()
            }

            Spacer()
        }
    }
    /// - Tag: settingsView_searchEngineDidChange_ns
    private func postSearchEngineDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.searchEngineDidChange,
            object: self
        )
    }
}

// MARK: - Desktop Mode
private struct DesktopModeGeneralSettings: View {

    @Default(.desktopMode)
    private var desktopMode

    var body: some View {
        HStack {
            Spacer()

            Toggle("Desktop Mode", isOn: $desktopMode)
                .onChange(of: desktopMode) {
                    postDesktopModeDidChange()
                }
            Spacer()
        }
    }

    /// - Tag: settingsView_desktopModeDidChange_ns
    private func postDesktopModeDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.desktopModeDidChange,
            object: self
        )
    }
}

// MARK: - User Agent
private struct UserAgentGeneralSettings: View {

    @Default(.desktopMode)
    private var desktopMode

    @Default(.customUserAgent)
    private var customUserAgent

    var body: some View {
        if desktopMode {
            HStack {
                Spacer()

                VStack(alignment: .leading, spacing: 6) {
                    Text("User Agent")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    TextField(
                        "Custom User Agent",
                        text: $customUserAgent,
                        axis: .vertical
                    )
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12, design: .monospaced))
                    .lineLimit(2...4)
                    .autocorrectionDisabled()
                    .onSubmit {
                        postCustomUserAgentDidChange()
                    }
                }
                .frame(width: 500)

                Spacer()
            }
        }
    }

    private func postCustomUserAgentDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.customUserAgentDidChange,
            object: self
        )
    }
}

// MARK: - Auto Retry
private struct AutoRetryGeneralSettings: View {

    @Default(.autoRetryEnabled)
    private var autoRetryEnabled

    var body: some View {
        HStack {
            Spacer()

            Toggle("Auto-Retry on Error", isOn: $autoRetryEnabled)
                .onChange(of: autoRetryEnabled) {
                    postAutoRetryEnabledDidChange()
                }

            Spacer()
        }
    }

    /// - Tag: settingsView_autoRetryEnabledDidChange_ns
    private func postAutoRetryEnabledDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.autoRetryEnabledDidChange,
            object: self
        )
    }
}

// MARK: - Retry Delay
private struct RetryDelayGeneralSettings: View {

    @Default(.retryDelay)
    private var retryDelay

    @Default(.autoRetryEnabled)
    private var autoRetryEnabled

    var body: some View {
        HStack {
            Spacer()
            if autoRetryEnabled {
                Stepper(
                    "Retry Delay: \(retryDelay)s",
                    value: $retryDelay,
                    in: 1...30
                )
            }
            Spacer()
        }
        .onChange(of: retryDelay) {
            postRetryDelayDidChange()
        }

    }

    /// - Tag: settingsView_retryDelayDidChange_ns
    private func postRetryDelayDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.retryDelayDidChange,
            object: self
        )
    }
}
