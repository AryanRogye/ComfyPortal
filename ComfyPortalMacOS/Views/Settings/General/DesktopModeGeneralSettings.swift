//
//  DesktopModeGeneralSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI
import Defaults

struct DesktopModeGeneralSettings: View {

    @Default(.desktopMode)
    private var desktopMode

    var body: some View {
        GeneralSettingsRow(header: "Desktop Mode") {
            Toggle("Desktop Mode", isOn: $desktopMode)
                .labelsHidden()
                .toggleStyle(.switch)
                .onChange(of: desktopMode) {
                    postDesktopModeDidChange()
                }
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
