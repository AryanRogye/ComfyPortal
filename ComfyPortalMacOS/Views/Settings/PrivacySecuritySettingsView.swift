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

    @Default(.enablePopupBlocking)
    private var enablePopupBlocking

    @Default(.enableNetworkBlocking)
    private var enableNetworkBlocking

    var body: some View {
        ScrollView {
            Form {
                VStack(alignment: .leading, spacing: 32) {
                    VStack(alignment: .leading, spacing: 8) {
                        Section {
                            Toggle("Block Popups", isOn: $enablePopupBlocking)
                            Toggle("Enable Network Blocking", isOn: $enableNetworkBlocking)
                        }
                    }
                }
            }
        }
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

}
