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

    #if DEBUG
    @Default(.showLogsOnWindow) private var showLogsOnWindow
    #endif

    var body: some View {
        GeneralSettingsRow(header: "Enable App Logging") {
            Toggle("Enable App Logging", isOn: $enableAppLogging)
                .labelsHidden()
                .toggleStyle(.switch)
        }
        #if DEBUG
        GeneralSettingsRow(header: "Show Logs On Window") {
            Toggle("Show Logs On Window", isOn: $showLogsOnWindow)
                .labelsHidden()
                .toggleStyle(.switch)
        }
        #endif
    }
}
