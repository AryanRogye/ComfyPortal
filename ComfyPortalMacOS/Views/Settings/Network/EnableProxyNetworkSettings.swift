//
//  EnableProxyNetworkSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/13/26.
//

import SwiftUI
import Defaults
import os

// MARK: - Enable Proxy
struct EnableProxyNetworkSettings: View {

    @Default(.enableProxy)
    private var enableProxy

    @Default(.proxyConfig)
    private var proxyConfig

    var body: some View {
        VStack(alignment: .leading, spacing: 32) {
            HStack {
                Spacer()
                Toggle("Enable Proxy", isOn: $enableProxy)
                    .disabled(!enableProxy && proxyConfig?.isValid != true)
                    .onChange(of: enableProxy) {
                        WebViewModel.postEnableProxyServer()
                    }
                Spacer()
            }
            HStack {
                Spacer()
                Text("Needs Restart On Change")
                Button("Restart") { restartApp() }
                Spacer()
            }
        }
    }

    func restartApp() {
        let appURL = Bundle.main.bundleURL

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true

        AppLogging[.startup].log("Restart Begin appURL: \(appURL.absoluteString)")

        NSWorkspace.shared.openApplication(
            at: appURL,
            configuration: configuration
        ) { _, error in
            if let error {
                AppLogging[.startup].error("Restart failed: \(error)")
                return
            }

            AppLogging[.startup].log("Restart Successful")
            NSApp.terminate(nil)
        }
    }
}
