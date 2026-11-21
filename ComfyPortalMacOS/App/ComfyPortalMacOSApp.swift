//
//  ComfyPortalMacOSApp.swift
//  ComfyPortalMacOS
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI
import Defaults
import LoggingCore

@main
struct ComfyPortalMacOSApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    @Default(.enableProxy)
    private var enableProxy

    @Default(.proxyConfig)
    private var proxyConfig

    @Default(.enableAppLogging) private var enableAppLogging

    var body: some Scene {
        // MARK: - Settings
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

        // MARK: - Blocked Requests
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

        Window("App Logs", id: "app-logs") {
            AppLogsView()
                .environment(LoggingCore.shared)
                .handlesExternalEvents(preferring: [], allowing: [])
        }
        .handlesExternalEvents(matching: [])
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .commandsRemoved()

        // MARK: - Main Window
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
            CommandGroup(replacing: .newItem) {
                Button("New Incognito Tab") {
                    appDelegate.tabManager.addTab(isPrivate: true, switchTo: true)
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])
            }
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") {
                    openSettings()
                }
                .keyboardShortcut(",", modifiers: .command)
                Button("Check For Updates") {
                    appDelegate.updateController.checkForUpdates()
                }
            }
            CommandGroup(after: .windowArrangement) {
                Divider()

                if enableAppLogging {
                    Button("Show Logs") {
                        openWindow(id: "app-logs")
                    }
                }
            }
            CommandGroup(after: .toolbar) {
                Button("Toggle Sidebar") {
                    withAnimation(.snappy(duration: 0.3)) {
                        appDelegate.comfyPortalVM.toggleTabBar()
                    }
                }
                .keyboardShortcut("s", modifiers: .command)
            }
            CommandMenu("Privacy") {
#if DEBUG
                Button("Create Test Prompt", systemImage: "key.viewfinder") {
                    appDelegate.appCoordinator?.createTestPasswordPrompt()
                }
#endif
                Button("View Blocked Requests") {
                    openWindow(id: "blocked-requests")
                }
            }
#if DEBUG
            CommandMenu("Debug") {
                Button("Print Elements On Page") {
                    Task {
                        do {
                            let elements = try await self.appDelegate.tabManager.getElementsOnFocusedPage()
                            print(elements ?? "No elements returned")
                        } catch {
                            print("Could not read page elements: \(error.localizedDescription)")
                        }
                    }
                }
                Button("Create Test Tabs") {
                    let urls = [
                        "https://www.apple.com",
                        "https://www.google.com",
                        "https://www.github.com",
                        "https://www.reddit.com",
                        "https://www.youtube.com",
                        "https://www.wikipedia.org",
                        "https://www.amazon.com",
                        "https://www.microsoft.com",
                        "https://www.netflix.com",
                        "https://www.spotify.com",
                        "https://www.twitch.tv",
                        "https://www.discord.com",
                        "https://www.stackoverflow.com",
                        "https://www.nytimes.com",
                        "https://www.bbc.com",
                        "https://www.cnn.com",
                        "https://www.nasa.gov",
                        "https://www.mozilla.org",
                        "https://www.cloudflare.com",
                        "https://www.figma.com",
                        "https://www.canva.com",
                        "https://www.linkedin.com",
                        "https://www.instagram.com",
                        "https://www.pinterest.com"
                    ]
                    Task {
                        for url in urls {
                            appDelegate.tabManager.addTab(switchTo: true, loadingUrl: URL(string: url)!)
                            try? await Task.sleep(for: .seconds(0.5))
                        }
                    }
                }
            }
#endif
            CommandMenu("Network") {
                Toggle("Enable Proxy", isOn: $enableProxy)
                    .disabled(!enableProxy && proxyConfig?.isValid != true)
                    .onChange(of: enableProxy) {
                        WebViewModel.postEnableProxyServer()
                    }

                Divider()

                Button("Proxy Settings…") {
                    SettingsRouter.open(.network)
                    openSettings()
                }

                if enableProxy {
                    if let proxyConfig {
                        Text("SOCKS5: \(proxyConfig.ip):\(proxyConfig.port)")
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
            }
        }
    }
}
