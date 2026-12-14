//
//  MCPPage.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/8/26.
//

#if canImport(MCPKit)

import SwiftUI
import MCPKit

struct MCPPage: View {

    @Environment(OnboardingModel.self) private var model
    @Environment(MCPManager.self) private var mcpManager

    /// True while the host and port fields are showing.
    @State private var isEditingAddress = false
    @State private var editedIP = ""
    @State private var editedPort = ""
    @State private var addressError: String?

    var body: some View {
        @Bindable var mcpManager = mcpManager
        OnboardingPageLayout(
            step: .mcp,
            eyebrow: "Agents",
            title: "Let your agent do the clicking",
            message: "Connect an AI agent to ComfyPortal so it can search the web, navigate pages, and help with tasks in your browser."
        ) {
            DemoPanel {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 4) {
                            RevealText(
                                Text("Enable Agent Access")
                                    .font(.system(size: 14, weight: .semibold)),
                                delay: 0.3,
                                duration: 1.3
                            )

                            RevealText(
                                Text("Starts a local MCP server. Disabled by default.")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary),
                                delay: 0.5,
                                duration: 1.3
                            )
                        }

                        Spacer(minLength: 0)

                        // .animation on the binding so the panel grows smoothly instead of snapping.
                        Toggle("Enable Agent Access", isOn: $mcpManager.isEnabled.animation(.smooth(duration: 0.45)))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .tint(.blue)
                    }

                    if mcpManager.isEnabled {
                        VStack(alignment: .leading, spacing: 16) {
                            Divider()
                                .opacity(0.5)

                            if isEditingAddress {
                                // Host and port fields, same rules as Settings > General > MCP.
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack(spacing: 8) {
                                        TextField("Host", text: $editedIP, prompt: Text("127.0.0.1"))
                                            .textFieldStyle(.roundedBorder)
                                        Text(":")
                                            .foregroundStyle(.secondary)
                                        TextField("Port", text: $editedPort, prompt: Text("8080"))
                                            .textFieldStyle(.roundedBorder)
                                            .frame(width: 80)
                                    }
                                    .font(.system(size: 13, design: .monospaced))
                                    .onSubmit { saveAddress() }

                                    if let addressError {
                                        Text(addressError)
                                            .font(.caption)
                                            .foregroundStyle(.red)
                                    }

                                    HStack {
                                        Spacer()
                                        Button("Cancel") {
                                            withAnimation(.snappy) { isEditingAddress = false }
                                        }
                                        .glassButtonStyle()

                                        Button("Save") { saveAddress() }
                                            .glassProminentButtonStyle()
                                            .tint(Color.comfyBlue)
                                    }
                                }
                                .transition(.blurReplace)
                            } else {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Connection address")
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)

                                        // String(...) so the port shows as 8080, not 8,080.
                                        Text("\(mcpManager.mcpIP):\(String(mcpManager.mcpPort))")
                                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                                            .foregroundStyle(.primary)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    Spacer()

                                    Button {
                                        startEditingAddress()
                                    } label: {
                                        Text("Change It?")
                                    }
                                    .glassButtonStyle()
                                }
                                .transition(.blurReplace)
                            }

                            if let error = mcpManager.error {
                                Text(error)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                            }
                        }
                        .transition(.blurReplace)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    /// Fills the fields with the current address and shows them.
    private func startEditingAddress() {
        editedIP = mcpManager.mcpIP
        editedPort = String(mcpManager.mcpPort)
        addressError = nil
        withAnimation(.snappy) { isEditingAddress = true }
    }

    /// Checks the fields, then hands them to MCPManager, which restarts the server.
    /// Example: "127.0.0.1" and "8081" -> server moves to 127.0.0.1:8081.
    private func saveAddress() {
        let host = editedIP.trimmingCharacters(in: .whitespaces)
        guard !host.isEmpty else {
            addressError = "Host cannot be empty."
            return
        }
        guard let port = Int(editedPort), (1024...65535).contains(port) else {
            addressError = "Port must be between 1024 and 65535."
            return
        }
        mcpManager.mcpIP = host
        mcpManager.mcpPort = port
        withAnimation(.snappy) { isEditingAddress = false }
    }
}

#endif
