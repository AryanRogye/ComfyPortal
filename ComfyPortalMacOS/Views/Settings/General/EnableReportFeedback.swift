//
//  EnableReportFeedback.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/5/26.
//

import SwiftUI

struct EnableReportFeedback: View {
    
    @Environment(DefaultsManager.self) var defaultsManager
    
    var body: some View {
        @Bindable var defaultsManager = defaultsManager
        GeneralSettingsOption(header: "Feedback") {
            GeneralSettingsRow(header: "Enable Report Feedback") {
                Toggle("Enable Report Feedback", isOn: $defaultsManager.enableFeedbackInApp)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            if defaultsManager.enableFeedbackInApp {
                Text("Trigger With ⌘⇧B")
                    .foregroundStyle(.secondary)
            }
        }
    }
}
