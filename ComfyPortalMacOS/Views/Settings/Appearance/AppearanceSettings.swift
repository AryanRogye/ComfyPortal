//
//  AppearanceSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/13/26.
//

import SwiftUI

struct AppearanceSettings: View {
    var body: some View {
        ScrollView {
            Form {
                VStack(alignment: .leading, spacing: 16) {

                    AppAppearanceSettingsView()

                    InactiveTabBackgroundSettingsView()
                        .padding(.vertical, 12)
                }
                .padding(.horizontal)
                .padding(.top)
            }
        }
    }

}

#Preview {
    @Previewable @State var webDownloads = WebDownloadManager()
    @Previewable @State var defaultsManager = DefaultsManager()

    AppearanceSettings()
        .frame(width: 860, height: 600)
        .environment(webDownloads)
        .environment(defaultsManager)
}

