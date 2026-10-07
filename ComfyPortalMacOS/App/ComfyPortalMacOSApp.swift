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

    var body: some Scene {
        WindowGroup {
            EmptyView().destroyViewWindow()
                .onAppear {

                }
                .onOpenURL { url in
                    if appDelegate.appCoordinator == nil {
                        appDelegate.appCoordinator = .init(thenLoad: url)
                    } else {
                        appDelegate.appCoordinator?.open(url)
                    }
                    dismiss()
                }
        }
        .defaultLaunchBehavior(.suppressed)
    }
}
