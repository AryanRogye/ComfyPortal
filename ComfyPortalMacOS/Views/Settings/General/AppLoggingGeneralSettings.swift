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
    /// Goes through DefaultsManager so DebugLogsOnWindow sees the change live.
    @Environment(DefaultsManager.self) private var defaultsManager
    #endif

    var body: some View {
        GeneralSettingsRow(header: "Enable App Logging") {
            Toggle("Enable App Logging", isOn: $enableAppLogging)
                .labelsHidden()
                .toggleStyle(.switch)
        }
        #if DEBUG
        @Bindable var defaultsManager = defaultsManager
        GeneralSettingsRow(header: "Show Logs On Window") {
            Toggle("Show Logs On Window", isOn: $defaultsManager.showLogsOnWindow)
                .labelsHidden()
                .toggleStyle(.switch)
        }
        #endif
    }
}
