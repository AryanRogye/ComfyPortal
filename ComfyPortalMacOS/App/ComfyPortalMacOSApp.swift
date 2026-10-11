//
//  ComfyPortalMacOSApp.swift
//  ComfyPortalMacOS
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI

@main
struct ComfyPortalMacOSApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some Scene {
        Settings {
            SettingsView()
                .environment(appDelegate.passwordManager)
        }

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
#if DEBUG
            CommandMenu("Privacy") {
                Button("Create Test Prompt", systemImage: "key.viewfinder") {
                    appDelegate.appCoordinator?.createTestPasswordPrompt()
                }
            }
#endif
        }
    }
}
