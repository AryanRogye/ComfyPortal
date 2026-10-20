//
//  NetworkSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/13/26.
//

import SwiftUI
import Defaults
import os

struct NetworkSettings: View {
    var body: some View {
        ScrollView {
            Form {
                VStack(alignment: .leading, spacing: 8) {
                    EnableProxyNetworkSettings()
                    ProxyConfigNetworkSettings()
                }
                .padding(.horizontal)
                .padding(.top)
            }
        }
    }
}

// MARK: - Enable Proxy
private struct EnableProxyNetworkSettings: View {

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

private struct ProxyConfigNetworkSettings: View {

    @State private var ip = ""
    @State private var port = ""

    @Default(.proxyConfig)
    private var proxyConfig

    private var enteredConfig: ProxyConfig {
        ProxyConfig(
            ip: ip.trimmingCharacters(in: .whitespacesAndNewlines),
            port: port.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    var body: some View {
        HStack {
            Spacer()

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    TextField(
                        "Host:",
                        text: $ip,
                        prompt: Text("example.com or 127.0.0.1")
                    )
                    .textFieldStyle(.roundedBorder)
                }

                HStack {
                    TextField(
                        "Port:",
                        text: $port,
                        prompt: Text("1080")
                    )
                    .textFieldStyle(.roundedBorder)
                }

                HStack {
                    Spacer()

                    Button("Save Proxy Server") {
                        proxyConfig = enteredConfig
                        postProxyConfigDidChange()
                    }
                    .disabled(
                        !enteredConfig.isValid ||
                        enteredConfig == proxyConfig
                    )
                }
            }
            .frame(width: 400)

            Spacer()
        }
        .task {
            if let proxyConfig {
                ip = proxyConfig.ip
                port = proxyConfig.port
            }
        }
    }

    /// - Tag: settingsView_postProxyConfigDidChange
    private func postProxyConfigDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.proxyConfigDidChange,
            object: self
        )
    }
}
