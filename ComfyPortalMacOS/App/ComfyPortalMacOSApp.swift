//
//  ComfyPortalMacOSApp.swift
//  ComfyPortalMacOS
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI
import Defaults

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

    var body: some Scene {
        Settings {
            SettingsView()
                .environment(appDelegate.passwordManager)
                .environment(appDelegate.webDownloadManager)
        }
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)

        Window("Blocked Requests", id: "blocked-requests") {
            BlockedListView()
                .environment(appDelegate.blockedStatsStore)
                .environment(appDelegate.faviconService)
        }
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)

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
                            thenLoad: url
                        )
                    } else {
                        appDelegate.appCoordinator?.open(url)
                    }
                    dismiss()
                }
        }
        .defaultLaunchBehavior(.suppressed)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") {
                    openSettings()
                }
                .keyboardShortcut(",", modifiers: .command)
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
