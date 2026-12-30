//
//  GeneralSettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI

struct GeneralSettingsView: View {
    var body: some View {
        ScrollView {
            Form {
                VStack(alignment: .leading, spacing: 16) {

                    DefaultBrowserSettings()

                    /// Downloads Location
                    DownloadsLocation()
                        .padding(.vertical, 12)

                    /// Tab Expiration
                    TabExpirationSettings()
                        .padding(.vertical, 12)

                    /// Panel Options
                    PanelOptionSettings()
                        .padding(.vertical, 12)

                    /// Search Engine
                    SearchEngineGeneralSettings()
                        .padding(.vertical, 12)

                    /// Desktop Mode
                    DesktopModeGeneralSettings()
                        .padding(.vertical, 12)

                    /// User Agent
                    UserAgentGeneralSettings()
                        .padding(.vertical, 12)

                    /// Retry Related
                    AutoRetryGeneralSettings()
                        .padding(.vertical, 12)

                    /// Retry Delay
                    RetryDelayGeneralSettings()
                        .padding(.vertical, 12)

#if canImport(MCPKit)
                    /// MCP Related
                    MCPGeneralSettings()
                        .padding(.vertical, 12)
#endif

                    /// Warn Before Quitting
                    WarnBeforeQuitting()
                        .padding(.vertical, 12)

                    /// App Logging
                    AppLoggingGeneralSettings()
                        .padding(.vertical, 12)

                    /// Feedback Reporting
                    EnableReportFeedback()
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

    GeneralSettingsView()
        .environment(webDownloads)
        .environment(defaultsManager)
}
