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

        appLogsScene
    }

    // MARK: - Main App Scene
    private var mainAppScene: some Scene {
        WindowGroup {
            EmptyView().destroyViewWindow()
                .onAppear {}
                .onOpenURL { url in
                    if appDelegate.appCoordinator == nil {
                        appDelegate.appCoordinator = .init(
                            shortcuts: appDelegate.shortcuts,
                            tabManager: appDelegate.tabManager,
                            faviconService: appDelegate.faviconService,
                            comfyPortalVM: appDelegate.comfyPortalVM,
                            passwordManager: appDelegate.passwordManager,
                            blockedStatsStore: appDelegate.blockedStatsStore,
                            webDownloadManager: appDelegate.webDownloadManager,
                            mcpManager: appDelegate.mcpManager,
                            updateController: appDelegate.updateController,
                            defaultsManager: appDelegate.defaultsManager,
                            thenLoad: url
                        )
                    } else {
                        appDelegate.appCoordinator?.open(url)
                    }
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
                .environment(appDelegate.tabManager.tabExpiration)
                .environment(appDelegate.mcpManager)
                .environment(appDelegate.updateController)
                .environment(appDelegate.passwordManager)
                .environment(appDelegate.webDownloadManager)
                .environment(appDelegate.defaultsManager)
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

    // MARK: - App Logs Scene
    private var appLogsScene: some Scene {
        Window("App Logs", id: "app-logs") {
            AppLogsView()
                .environment(LoggingCore.shared)
                .handlesExternalEvents(preferring: [], allowing: [])
        }
        .handlesExternalEvents(matching: [])
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .commandsRemoved()
    }
}
