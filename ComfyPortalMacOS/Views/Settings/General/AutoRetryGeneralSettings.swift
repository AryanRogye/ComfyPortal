//
//  AutoRetryGeneralSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI
import Defaults

// MARK: - Auto Retry
struct AutoRetryGeneralSettings: View {

    @Default(.autoRetryEnabled)
    private var autoRetryEnabled

    var body: some View {
        GeneralSettingsRow(header: "Auto-Retry on Error") {
            Toggle("Auto-Retry on Error", isOn: $autoRetryEnabled)
                .labelsHidden()
                .toggleStyle(.switch)
                .onChange(of: autoRetryEnabled) {
                    postAutoRetryEnabledDidChange()
                }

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
struct RetryDelayGeneralSettings: View {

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
