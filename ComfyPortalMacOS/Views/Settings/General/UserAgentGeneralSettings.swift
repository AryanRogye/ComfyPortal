//
//  UserAgentGeneralSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI
import Defaults

struct UserAgentGeneralSettings: View {

    @Default(.desktopMode)
    private var desktopMode

    @Default(.customUserAgent)
    private var customUserAgent

    var body: some View {
        if desktopMode {
            GeneralSettingsOption(header: "Custom User Agent") {
                TextField(
                    "",
                    text: $customUserAgent,
                    axis: .vertical
                )
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12, design: .monospaced))
                .lineLimit(2...4)
                .autocorrectionDisabled()
                .onSubmit {
                    postCustomUserAgentDidChange()
                }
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
