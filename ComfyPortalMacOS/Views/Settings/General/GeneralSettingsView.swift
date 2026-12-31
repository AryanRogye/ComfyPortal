//
//  GeneralSettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI
#if canImport(MCPKit)
import MCPKit
#endif

struct GeneralSettingsView: View {
    var body: some View {
        ScrollView {
            Form {

                // MARK: - Browser Settings
                Section("Browser") {
                    /// Default Browser
                    DefaultBrowserSettings()
                        .padding(.vertical, 6)

                    /// Search Engine
                    SearchEngineGeneralSettings()
                        .padding(.vertical, 6)

                    /// Desktop Mode
                    DesktopModeGeneralSettings()
                        .padding(.vertical, 6)

                    /// User Agent
                    UserAgentGeneralSettings()
                        .padding(.vertical, 6)
                }

                // MARK: - Page Loading
                Section("Page Loading") {
                    /// Retry Related
                    AutoRetryGeneralSettings()
                        .padding(.vertical, 6)

                    /// Retry Delay
                    RetryDelayGeneralSettings()
                        .padding(.vertical, 6)

                }

                // MARK: - Downloads
                Section("Downloads") {
                    DownloadsLocation()
                        .padding(.vertical, 6)
                }

                // MARK: - Tabs
                Section("Tabs") {
                    /// Tab Expiration
                    TabExpirationSettings()
                        .padding(.vertical, 6)
                }

                // MARK: - Browser Panels
                Section("Browser Panels") {
                    /// Panel Options
                    PanelOptionSettings()
                        .padding(.vertical, 6)
                }

                // MARK: - Application
                Section("Application") {
                    /// Warn Before Quitting
                    WarnBeforeQuitting()
                        .padding(.vertical, 6)
                }

                // MARK: - MCP
#if canImport(MCPKit)
                Section("Model Context Protocol (MCP)") {
                    /// MCP Related
                    MCPGeneralSettings()
                        .padding(.vertical, 6)
                }
#endif

                // MARK: - Diagnostics & Feedback
                Section("Diagnostics & Feedback") {
                    /// App Logging
                    AppLoggingGeneralSettings()
                        .padding(.vertical, 6)

                    /// Feedback Reporting
                    EnableReportFeedback()
                        .padding(.vertical, 6)
                }
            }
            .formStyle(.grouped)
        }
    }
}

/// A stand-in MCP manager for the preview. Making one doesn't start the server.
/// It has its own token name so the preview never touches the real one.
@MainActor
private func previewMCPManager() -> MCPManager {
#if canImport(MCPKit)
    MCPManager(
        serverName: "ComfyPortalPreview",
        serverVersion: "1.0.0",
        bearerKeychainTokenServiceName: "ComfyPortal.MCP.Preview",
        tools: [.listTabs, .createNewTab]
    )
#else
    MCPManager()
#endif
}

#Preview {
    @Previewable @State var webDownloads = WebDownloadManager()
    @Previewable @State var defaultsManager = DefaultsManager()
    @Previewable @State var tabExpiration = TabExpirationManager()
    @Previewable @State var mcpManager = previewMCPManager()

    /// MCP's "View Configuration" and "Explore Tools" links need a NavigationStack.
    NavigationStack {
        GeneralSettingsView()
    }
    .frame(width: 700, height: 600)
    .environment(webDownloads)
    .environment(defaultsManager)
    .environment(tabExpiration)
    .environment(mcpManager)
}
