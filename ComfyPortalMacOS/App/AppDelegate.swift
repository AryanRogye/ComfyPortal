//
//  AppDelegate.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import AppKit

class AppDelegate: NSObject, NSApplicationDelegate {

    var appCoordinator: AppCoordinator?
    public let shortcuts = Shortcuts()
    public let tabManager = TabManager()
    public let faviconService = FaviconService()
    public let comfyPortalVM = ComfyPortalViewModel()
    public let passwordManager = PasswordManager()
    public let blockedStatsStore = BlockStatsStore()

    public func applicationDidFinishLaunching(_ notification: Notification) {
        guard !ProcessInfo.isSwiftUIPreview else { return }

        // URL delivery may have already created the coordinator during launch.
        guard appCoordinator == nil else { return }

        appCoordinator = AppCoordinator(
            shortcuts: shortcuts,
            tabManager: tabManager,
            faviconService: faviconService,
            comfyPortalVM: comfyPortalVM,
            passwordManager: passwordManager,
            blockedStatsStore: blockedStatsStore
        )
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        return true
    }

    public func applicationWillTerminate(_ notification: Notification) {
    }

    func application(
        _ application: NSApplication,
        open urls: [URL]
    ) {
        for url in urls {
            print("Received URL:", url)

            guard url.scheme == "http" || url.scheme == "https" else {
                continue
            }

            if appCoordinator == nil {
                appCoordinator = .init(
                    shortcuts: shortcuts,
                    tabManager: tabManager,
                    faviconService: faviconService,
                    comfyPortalVM: comfyPortalVM,
                    passwordManager: passwordManager,
                    blockedStatsStore: blockedStatsStore,
                    thenLoad: url
                )
            } else {
                appCoordinator?.open(url)
            }
        }
    }

    func applicationShouldTerminate(
        _ sender: NSApplication
    ) -> NSApplication.TerminateReply {

        print("Called Terminate, Saving")

        appCoordinator?.saveTabs()

        return .terminateNow
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
}
