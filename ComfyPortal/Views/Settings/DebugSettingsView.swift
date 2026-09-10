//
//  DebugSettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/7/26.
//

#if DEBUG
import SwiftUI

struct DebugSettingsView: View {

    @Bindable var defaultsManager: DefaultsManager

    var body: some View {
        Section {
            LabeledContent("Top Bar Border") {
                Toggle(
                    "",
                    isOn: $defaultsManager.showTopBarBorder
                )
                .toggleStyle(.switch)
            }
        } header: {
            Label("Debug", systemImage: "cable.coaxial")
        }
    }
}
#endif
