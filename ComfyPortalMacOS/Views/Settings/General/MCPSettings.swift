//
//  MCPSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

#if canImport(MCPKit)

import SwiftUI
import MCPKit
import Defaults

struct MCPGeneralSettings: View {
    @Environment(MCPManager.self) var mcpManager

    @State private var editedIP = ""
    @State private var editedPort = ""
    @State private var validationError: String?

    private var hasChanges: Bool {
        editedIP != mcpManager.mcpIP ||
        editedPort != String(mcpManager.mcpPort)
    }

    @Default(.allowMCPToReadConsoleAndNetwork)
    private var allowMCPToReadConsoleAndNetwork: Bool

    var body: some View {
        @Bindable var mcpManager = mcpManager

        GeneralSettingsOption(header: "MCP") {
            GeneralSettingsRow(header: "Enable MCP Server") {
                Toggle("Enable MCP Server", isOn: $mcpManager.isEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }

            VStack(alignment: .leading, spacing: 12) {
                TextField(
                    "Host:",
                    text: $editedIP,
                    prompt: Text("127.0.0.1")
                )
                .textFieldStyle(.roundedBorder)

                TextField(
                    "Port:",
                    text: $editedPort,
                    prompt: Text("1080")
                )
                .textFieldStyle(.roundedBorder)

                if let error = validationError ?? mcpManager.error {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                HStack {
                    VStack(alignment: .leading) {
                        Text("Let Agents Inspect Pages")
                        Text("Agents can read console messages and network requests, and run commands in the console. These can include private info from sites you're signed in to.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: $allowMCPToReadConsoleAndNetwork)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .onChange(of: allowMCPToReadConsoleAndNetwork) {
                            postAllowMCPToReadConsoleAndNetwork()
                        }
                }

                HStack {

                    NavigationLink {
                        MCPConfigurationView(mcpManager: mcpManager)
                    } label: {
                        Text("View Configuration")
                    }

                    NavigationLink {
                        MCPToolsView()
                    } label: {
                        Text("Explore Tools")
                    }

                    Spacer()

                    Button("Save") {
                        saveSettings()
                    }
                    .disabled(!hasChanges)
                }
            }
        }
        .onAppear {
            editedIP = mcpManager.mcpIP
            editedPort = String(mcpManager.mcpPort)
        }
    }

    private func saveSettings() {
        guard let port = Int(editedPort),
              (1024...65535).contains(port) else {
            validationError = "Port must be between 1024 and 65535."
            return
        }

        guard !editedIP.trimmingCharacters(in: .whitespaces).isEmpty else {
            validationError = "Host cannot be empty."
            return
        }

        validationError = nil

        mcpManager.mcpIP = editedIP
        mcpManager.mcpPort = port
    }

    /// - Tag: settingsView_didAllowMCPToReadConsoleAndNetwork
    private func postAllowMCPToReadConsoleAndNetwork() {
        NotificationCenter.default.post(
            name: WebViewModel.didAllowMCPToReadConsoleAndNetwork,
            object: self
        )
    }
}


struct MCPToolsView: View {

    @Environment(MCPManager.self) var mcpManager
    @State private var searchText = ""
    @State private var expandedTools: Set<Tool.Keys> = []

    private var filteredTools: [Tool.Keys] {
        mcpManager.tools.filter {
            searchText.isEmpty ||
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.description.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                TextField("Search tools", text: $searchText)
                    .textFieldStyle(.roundedBorder)

                LazyVStack(spacing: 10) {
                    ForEach(filteredTools, id: \.self) { tool in
                        toolCard(tool)
                    }
                }

                if filteredTools.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(20)
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .top
        )
        .navigationTitle("Explore Tools")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "wrench.and.screwdriver")
                    .font(.title2)
                    .foregroundStyle(.tint)

                Text("Available MCP Tools")
                    .font(.title2.bold())

                Spacer()

                Text("\(mcpManager.tools.count) Tools")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            Text("Explore the tools available to connected AI agents. Select a tool to view its parameters and requirements.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func toolCard(_ tool: Tool.Keys) -> some View {
        let isExpanded = expandedTools.contains(tool)

        return VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.snappy(duration: 0.2)) {
                    if isExpanded {
                        expandedTools.remove(tool)
                    } else {
                        expandedTools.insert(tool)
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: tool.icon)
                        .font(.system(size: 15))
                        .foregroundStyle(.tint)
                        .frame(width: 32, height: 32)
                        .background(Color.accentColor.opacity(0.1))
                        .clipShape(
                            RoundedRectangle(cornerRadius: 8)
                        )

                    VStack(alignment: .leading, spacing: 4) {
                        Text(tool.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)

                        Text(tool.description)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(isExpanded ? nil : 2)
                            .multilineTextAlignment(.leading)
                    }

                    Spacer(minLength: 8)

                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(
                            .degrees(isExpanded ? 180 : 0)
                        )
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                Divider()

                toolDetails(tool)
            }
        }
        .padding(14)
        .background(
            Color(nsColor: .controlBackgroundColor)
        )
        .clipShape(
            RoundedRectangle(cornerRadius: 10)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .stroke(
                    Color.primary.opacity(0.08),
                    lineWidth: 1
                )
        }
    }

    private func toolDetails(_ tool: Tool.Keys) -> some View {
        let properties = properties(for: tool)
        let required = requiredParameters(for: tool)

        return VStack(alignment: .leading, spacing: 12) {
            if properties.isEmpty {
                Label(
                    "This tool requires no parameters.",
                    systemImage: "checkmark.circle"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            } else {
                HStack {
                    Text("Parameters")
                        .font(.subheadline.weight(.semibold))

                    Spacer()

                    Text("\(properties.count) Total")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                ForEach(
                    properties.keys.sorted(),
                    id: \.self
                ) { name in
                    if let property = properties[name] {
                        parameterRow(
                            name: name,
                            property: property,
                            required: required.contains(name)
                        )
                    }
                }
            }
        }
    }

    private func parameterRow(
        name: String,
        property: MCP.Value,
        required: Bool
    ) -> some View {
        let details = objectValue(property)
        let type = details["type"]?.stringValue ?? "unknown"
        let description = details["description"]?.stringValue ?? ""

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Text(name)
                    .font(
                        .system(
                            .caption,
                            design: .monospaced
                        )
                    )
                    .fontWeight(.semibold)
                    .textSelection(.enabled)

                Text(type)
                    .font(
                        .system(
                            size: 10,
                            design: .monospaced
                        )
                    )
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(
                        Color.primary.opacity(0.06)
                    )
                    .clipShape(Capsule())

                Spacer()

                Text(
                    required ? "Required" : "Optional"
                )
                .font(.caption2.weight(.medium))
                .foregroundStyle(
                    required
                    ? Color.orange
                    : Color.secondary
                )
            }

            if !description.isEmpty {
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .background(
            Color(nsColor: .textBackgroundColor)
                .opacity(0.6)
        )
        .clipShape(
            RoundedRectangle(cornerRadius: 6)
        )
    }

    // MARK: - MCP Schema Parsing

    private func objectValue(
        _ value: MCP.Value
    ) -> [String: MCP.Value] {
        guard case .object(let object) = value else {
            return [:]
        }

        return object
    }

    private func properties(
        for tool: Tool.Keys
    ) -> [String: MCP.Value] {
        let schema = objectValue(tool.tool.inputSchema)

        guard let value = schema["properties"] else {
            return [:]
        }

        return objectValue(value)
    }

    private func requiredParameters(
        for tool: Tool.Keys
    ) -> Set<String> {
        let schema = objectValue(tool.tool.inputSchema)

        guard let value = schema["required"],
              case .array(let values) = value else {
            return []
        }

        return Set(
            values.compactMap { $0.stringValue }
        )
    }

    // MARK: - Tool Icons

}
struct MCPConfigurationView: View {

    @Bindable var mcpManager: MCPManager
    @State private var showToken = false
    @State private var copiedSnippet: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header & Status
                header

                // Bearer Token Card
                VStack(alignment: .leading, spacing: 12) {
                    loadNewBearerToken

                    bearerTokenView

                    if let bearerError = mcpManager.bearerError {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                            Text(bearerError)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }
                }
                .padding(14)
                .background(Color(nsColor: .controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                )

                // Configuration Snippets
                if let bearerToken = mcpManager.bearerToken, showToken {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Client Setup Snippets")
                            .font(.headline)

                        MCPCodeSnippetCard(
                            title: "Codex",
                            subtitle: "config.toml",
                            badge: "TOML",
                            icon: "chevron.left.forwardslash.chevron.right",
                            code: """
                            [mcp_servers.comfyportal]
                            url = "http://\(mcpManager.mcpIP):\(mcpManager.mcpPort)/mcp"
                            http_headers = { Authorization = "Bearer \(bearerToken)" }
                            """,
                            snippetId: "codex",
                            copiedSnippet: $copiedSnippet
                        )

                        MCPCodeSnippetCard(
                            title: "Claude Code CLI",
                            subtitle: "Terminal Command",
                            badge: "CLI",
                            icon: "terminal",
                            code: "claude mcp add --transport http ComfyPortal http://\(mcpManager.mcpIP):\(mcpManager.mcpPort)/mcp --header \"Authorization: Bearer \(bearerToken)\"",
                            snippetId: "claude",
                            copiedSnippet: $copiedSnippet
                        )

                        MCPCodeSnippetCard(
                            title: "Antigravity",
                            subtitle: "~/.gemini/config/mcp_config.json",
                            badge: "JSON",
                            icon: "cpu",
                            code: """
                            {
                              "mcpServers": {
                                "ComfyPortalMCP": {
                                  "url": "http://\(mcpManager.mcpIP):\(mcpManager.mcpPort)/mcp",
                                  "headers": {
                                    "Authorization": "Bearer \(bearerToken)"
                                  }
                                }
                              }
                            }
                            """,
                            snippetId: "antigravity",
                            copiedSnippet: $copiedSnippet
                        )
                    }
                }
            }
            .padding(20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "server.rack")
                    .font(.title2)
                    .foregroundStyle(.tint)
                Text("MCP Client Configuration")
                    .font(.title2.bold())
            }
            Text("Copy and paste these snippets into your agent or editor configuration to connect to ComfyPortal.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var loadNewBearerToken: some View {
        HStack {
            Label("Authentication", systemImage: "key.fill")
                .font(.headline)
            Spacer()
            Button {
                withAnimation(.snappy(duration: 0.2)) {
                    self.mcpManager.loadNewBearerToken()
                }
            } label: {
                Label("Regenerate Token", systemImage: "arrow.triangle.2.circlepath")
                    .font(.caption)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    @ViewBuilder
    private var bearerTokenView: some View {
        if let bearerToken = mcpManager.bearerToken {
            HStack(spacing: 10) {
                Group {
                    if showToken {
                        Text(bearerToken)
                            .font(.system(.body, design: .monospaced))
                            .textSelection(.enabled)
                    } else {
                        Text("••••••••••••••••••••••••••••••••")
                            .font(.system(.body, design: .monospaced))
                    }
                }
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Color(nsColor: .textBackgroundColor).opacity(0.6))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                )

                Button {
                    withAnimation(.snappy(duration: 0.15)) {
                        showToken.toggle()
                    }
                } label: {
                    Image(systemName: showToken ? "eye.slash.fill" : "eye.fill")
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(.borderless)
                .help(showToken ? "Hide Token" : "Show Token")

                Button {
                    copyToClipboard(bearerToken, id: "token")
                } label: {
                    Image(systemName: copiedSnippet == "token" ? "checkmark" : "doc.on.doc")
                        .foregroundColor(copiedSnippet == "token" ? .green : .primary)
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(.borderless)
                .help("Copy Bearer Token")
            }
        }

    }

    private func copyToClipboard(_ text: String, id: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        withAnimation(.snappy(duration: 0.15)) {
            copiedSnippet = id
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            if copiedSnippet == id {
                withAnimation(.snappy(duration: 0.15)) {
                    copiedSnippet = nil
                }
            }
        }
    }
}

struct MCPCodeSnippetCard: View {
    let title: String
    let subtitle: String
    let badge: String
    let icon: String
    let code: String
    let snippetId: String
    @Binding var copiedSnippet: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(title, systemImage: icon)
                    .font(.subheadline.bold())

                Text(badge)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.06))
                    .clipShape(Capsule())

                Spacer()

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button {
                    copyToClipboard(code)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                        Text(isCopied ? "Copied" : "Copy")
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(isCopied ? Color.green : Color.primary)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Color(nsColor: .textBackgroundColor).opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private var isCopied: Bool {
        copiedSnippet == snippetId
    }

    private func copyToClipboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        withAnimation(.snappy(duration: 0.15)) {
            copiedSnippet = snippetId
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            if copiedSnippet == snippetId {
                withAnimation(.snappy(duration: 0.15)) {
                    copiedSnippet = nil
                }
            }
        }
    }
}

#endif
