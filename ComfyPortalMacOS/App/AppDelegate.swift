//
//  AppDelegate.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import AppKit

class AppDelegate: NSObject, NSApplicationDelegate {

    var appCoordinator: AppCoordinator?

    public func applicationDidFinishLaunching(_ notification: Notification) {
        guard !ProcessInfo.isSwiftUIPreview else { return }

        // URL delivery may have already created the coordinator during launch.
        guard appCoordinator == nil else { return }

        appCoordinator = AppCoordinator()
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
                appCoordinator = .init(thenLoad: url)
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
