//
//  AppLoggingGeneralSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI
import Defaults

struct AppLoggingGeneralSettings: View {
    @Default(.enableAppLogging) private var enableAppLogging


    var body: some View {
        GeneralSettingsRow(header: "Enable App Logging") {
            Toggle("Enable App Logging", isOn: $enableAppLogging)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }
}
