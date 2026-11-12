//
//  TabExpirationSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/11/26.
//

import SwiftUI

struct TabExpirationSettings: View {

    @Environment(TabExpirationManager.self) var tabExpirationManager

    var body: some View {
        @Bindable var tabExpirationManager = tabExpirationManager
        GeneralSettingsOption(header: "Tab Expiration") {
            Picker("Tab Expiration", selection: $tabExpirationManager.tabExpirationTime) {
                ForEach(TabExpirationTime.allCases, id: \.self) { time in
                    Text(time.rawValue).tag(time)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
        }
    }
}
