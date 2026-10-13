//
//  NetworkSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/13/26.
//

import SwiftUI
import Defaults

struct NetworkSettings: View {

    @Default(.enableProxy)
    private var enableProxy

    @Default(.proxyConfig)
    private var proxyConfig

    @State private var ip = ""
    @State private var port = ""

    private var enteredConfig: ProxyConfig {
        ProxyConfig(
            ip: ip.trimmingCharacters(in: .whitespacesAndNewlines),
            port: port.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    var body: some View {
        ScrollView {
            Form {
                Section {
                    Toggle("Enable Proxy", isOn: $enableProxy)
                        .disabled(!enableProxy && proxyConfig?.isValid != true)
                        .onChange(of: enableProxy) {
                            WebViewModel.postEnableProxyServer()
                        }
                    Text("Use a SOCKS5 proxy for browser traffic. Save a server before enabling it.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Proxy Server") {
                    TextField("Host", text: $ip, prompt: Text("example.com or 127.0.0.1"))
                    TextField("Port", text: $port, prompt: Text("1080"))
                }

                Section {
                    HStack {
                        Spacer()
                        Button("Save Proxy Server") {
                            proxyConfig = enteredConfig
                            postProxyConfigDidChange()
                        }
                        .disabled(!enteredConfig.isValid || enteredConfig == proxyConfig)
                    }
                }
            }
            .formStyle(.grouped)
            .padding()
        }
        .task {
            if let proxyConfig {
                ip = proxyConfig.ip
                port = proxyConfig.port
            }
        }
    }

    private func postProxyConfigDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.proxyConfigDidChange,
            object: self
        )
    }
}
