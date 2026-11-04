//
//  WarnBeforeQuitting.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI

struct WarnBeforeQuitting: View {

    @Environment(DefaultsManager.self) var defaultsManager

    var body: some View {

        @Bindable var defaultsManager = defaultsManager

        GeneralSettingsRow(header: "Warn Before Quitting") {
            Toggle("Warn Before Quitting", isOn: $defaultsManager.warnBeforeQuitting)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }
}
