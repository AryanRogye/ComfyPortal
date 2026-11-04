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

    @Default(.blockingAds)
    private var blockingAds

    var body: some View {
        ScrollView {
            Form {
                VStack(alignment: .leading, spacing: 8) {
                    Section {
                        Toggle("Block Popups", isOn: $enablePopupBlocking)
                        Toggle("Enable Network Blocking", isOn: $enableNetworkBlocking)
                        Toggle("Block Ads", isOn: $blockingAds)
                    }
                }
                .padding(.horizontal)
                .padding(.top)
            }
        }
        .onChange(of: enablePopupBlocking) {
            postEnablePopupBlockingDidChange()
        }
        .onChange(of: enableNetworkBlocking) {
            postEnableNetworkBlockingDidChange()
        }
        .onChange(of: blockingAds) {
            postBlockingAds()
        }
    }

    /// - Tag: settingsView_blockingAdsDidChange
    private func postBlockingAds() {
        NotificationCenter.default.post(
            name: WebViewModel.blockingAdsDidChange,
            object: self
        )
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
