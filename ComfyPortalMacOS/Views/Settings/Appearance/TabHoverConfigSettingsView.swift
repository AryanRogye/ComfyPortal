//
//  TabHoverConfigSettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/6/26.
//

import SwiftUI

struct TabHoverConfigSettingsView: View {

    @Environment(DefaultsManager.self) var defaultsManager

    var body: some View {
        @Bindable var defaultsManager = defaultsManager
        VStack(alignment: .leading) {
            Text("Tab Hover")
                .font(
                    .system(
                        size: 13,
                        weight: .semibold
                    )
                )
                .foregroundStyle(.secondary)

            Picker("Hover Time", selection: $defaultsManager.tabHoverTime) {
                ForEach(TabHoverTime.allCases, id: \.self) { config in
                    Text(config.rawValue).tag(config)
                }
            }

            if defaultsManager.tabHoverTime != .never {
                HStack {
                    Text("Show Process Details")
                    Spacer()
                    Toggle("", isOn: $defaultsManager.showHoverPreviewProcessDetails)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
            }
        }
    }
}
