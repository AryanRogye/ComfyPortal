//
//  ComfyPortalMacOSApp.swift
//  ComfyPortalMacOS
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI
import LoggingCore

@main
struct ComfyPortalMacOSApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.dismiss) private var dismiss

    var body: some Scene {
        mainAppScene

        settingsScene

        blockedRequestsScene

        historyScene

        appLogsScene
    }

    // MARK: - Main App Scene
    private var mainAppScene: some Scene {
        WindowGroup {
            EmptyView().destroyViewWindow()
                .onAppear {}
                .onOpenURL { url in
                    appDelegate.openUrl(url)
                    dismiss()
                }
        }
        .handlesExternalEvents(matching: ["*"])
        .defaultLaunchBehavior(.suppressed)
        .commands {
            ComfyPortalCommands(appDelegate: appDelegate)
        }
    }

    // MARK: - Settings Scene
    private var settingsScene: some Scene {
        Settings {
            SettingsView()
                .environment(appDelegate.profileManager)
                .environment(appDelegate.tabManager)
                .environment(appDelegate.tabManager.tabExpiration)
                .environment(appDelegate.mcpManager)
                .environment(appDelegate.updateController)
                .environment(appDelegate.passwordManager)
                .environment(appDelegate.webDownloadManager)
                .environment(appDelegate.defaultsManager)
                .environment(appDelegate.analyticsManager)
        }
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
    }

    // MARK: - Blocked Scene
    private var blockedRequestsScene: some Scene {
        Window("Blocked Requests", id: "blocked-requests") {
            BlockedListView()
                .environment(appDelegate.blockedStatsStore)
                .environment(appDelegate.faviconService)
                .handlesExternalEvents(preferring: [], allowing: [])
        }
        .handlesExternalEvents(matching: [])
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .commandsRemoved()
    }

    // MARK: - History Scene
    private var historyScene: some Scene {
        Window("History", id: "all-history") {
            HistoryView()
                .environment(appDelegate.tabManager.services.searchCoordinator)
                .environment(appDelegate.faviconService)
        }
        .defaultSize(width: 920, height: 560)
        .handlesExternalEvents(matching: [])
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .commandsRemoved()
    }

    // MARK: - App Logs Scene
    private var appLogsScene: some Scene {
        Window("App Logs", id: "app-logs") {
            AppLogsView()
                .environment(LoggingCore.shared)
                .handlesExternalEvents(preferring: [], allowing: [])
        }
        .defaultSize(width: 920, height: 560)
        .handlesExternalEvents(matching: [])
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .commandsRemoved()
    }
}
