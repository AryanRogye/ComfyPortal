import AppKit
import MCP
import SwiftUI

struct ContentView: View {
    @State private var connection = MCPConnection()
    @State private var selection: String?
    @State private var isShowingConnection = false

    var body: some View {
        NavigationSplitView {
            List(connection.tools, id: \.name, selection: $selection) { tool in
                Label(tool.name, systemImage: "wrench")
                    .tag(tool.name)
            }
            .navigationTitle("Tools")
            .navigationSplitViewColumnWidth(min: 200, ideal: 235)
            .toolbar {
                Button("Connection", systemImage: "point.3.connected.trianglepath.dotted") {
                    isShowingConnection = true
                }
            }
        } detail: {
            if let tool = connection.tools.first(where: { $0.name == selection }) {
                ToolRunner(tool: tool, connection: connection)
                    .id(tool.name)
            } else if let serverName = connection.serverName {
                ContentUnavailableView(
                    connection.tools.isEmpty ? "No Tools Available" : "Select a Tool",
                    systemImage: "wrench.and.screwdriver",
                    description: Text(serverName)
                )
            } else {
                ContentUnavailableView {
                    Label("Connect to an MCP Server", systemImage: "point.3.connected.trianglepath.dotted")
                } actions: {
                    Button("Connect…") { isShowingConnection = true }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .frame(minWidth: 740, minHeight: 500)
        .sheet(isPresented: $isShowingConnection) {
            ConnectionSheet(connection: connection) {
                selection = connection.tools.first?.name
            }
        }
    }
}

private struct ConnectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("mcpEndpoint") private var endpoint = "http://127.0.0.1:8085/mcp"
    @State private var token = ""
    let connection: MCPConnection
    let onConnectionChanged: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Server Connection").font(.title2.bold())
            Form {
                TextField("Endpoint", text: $endpoint)
                    .monospaced()
                SecureField("Bearer token", text: $token, prompt: Text("Optional"))
            }
            .disabled(connection.isBusy)

            if let error = connection.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
            } else if let serverName = connection.serverName {
                Label(serverName, systemImage: "checkmark.circle")
                    .foregroundStyle(.secondary)
            }

            HStack {
                if connection.serverName != nil {
                    Button("Disconnect") {
                        Task {
                            await connection.disconnect()
                            onConnectionChanged()
                            dismiss()
                        }
                    }
                }
                Spacer()
                if connection.isBusy { ProgressView().controlSize(.small) }
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Connect") {
                    Task {
                        await connection.connect(endpoint: endpoint, token: token)
                        onConnectionChanged()
                        if connection.serverName != nil { dismiss() }
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
            .disabled(connection.isBusy)
        }
        .padding(24)
        .frame(width: 520)
        .interactiveDismissDisabled(connection.isBusy)
    }
}

private struct ToolRunner: View {
    let tool: Tool
    let connection: MCPConnection
    let fields: [ToolParameter]?
    @State private var draft: ToolParameterDraft
    @State private var useRawJSON = false
    @State private var arguments = "{}"
    @State private var lastGeneratedJSON = "{}"
    @State private var response: [Tool.Content]?
    @State private var duration: Duration?
    @State private var failed = false
    @State private var errorMessage: String?
    @State private var isRunning = false

    init(tool: Tool, connection: MCPConnection) {
        self.tool = tool
        self.connection = connection
        let fields = ToolParameter.fields(for: tool.inputSchema)
        self.fields = fields
        _draft = State(initialValue: ToolParameterDraft(fields: fields ?? []))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(tool.name).font(.title.bold()).textSelection(.enabled)
                    if let description = tool.description, !description.isEmpty {
                        Text(description).foregroundStyle(.secondary)
                    }
                }
                DisclosureGroup("Input Schema") {
                    Text(MCPConnection.formattedJSON(tool.inputSchema))
                        .font(.system(.callout, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 8)
                }
                Divider()
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(useRawJSON || fields == nil ? "JSON Arguments" : "Parameters").font(.headline)
                        Spacer()
                        if let fields {
                            Button(useRawJSON ? "Use Parameters" : "Edit JSON") {
                                if !useRawJSON, arguments == lastGeneratedJSON,
                                   let values = try? draft.arguments(for: fields) {
                                    lastGeneratedJSON = MCPConnection.formattedJSON(values)
                                    arguments = lastGeneratedJSON
                                }
                                useRawJSON.toggle()
                            }
                        }
                    }
                    if useRawJSON || fields == nil {
                        JSONArgumentsEditor(text: $arguments)
                            .frame(minHeight: 110, idealHeight: 140)
                            .padding(5)
                            .background(.background, in: .rect(cornerRadius: 6))
                            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.quaternary) }
                    } else if let fields {
                        ToolParametersView(fields: fields, draft: $draft)
                    }
                }
                HStack {
                    Button("Run Tool", systemImage: "play.fill") {
                        Task { await run() }
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(isRunning || connection.isBusy)
                    if isRunning { ProgressView().controlSize(.small) }
                }
                ToolResponse(content: response, duration: duration, failed: failed, errorMessage: errorMessage)
            }
            .padding(24)
            .frame(maxWidth: 920, alignment: .leading)
        }
    }

    private func run() async {
        guard !isRunning else { return }
        isRunning = true
        response = nil
        duration = nil
        errorMessage = nil
        failed = false
        let start = ContinuousClock.now
        defer {
            duration = start.duration(to: .now)
            isRunning = false
        }
        do {
            let payload: String
            if let fields, !useRawJSON {
                payload = MCPConnection.formattedJSON(try draft.arguments(for: fields))
            } else {
                payload = arguments
            }
            let result = try await connection.call(tool: tool.name, arguments: payload)
            response = result.content
            failed = result.isError == true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct ToolResponse: View {
    let content: [Tool.Content]?
    let duration: Duration?
    let failed: Bool
    let errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Response").font(.headline)
                Spacer()
                if let duration {
                    Text(duration.formatted(.units(allowed: [.seconds, .milliseconds], width: .abbreviated)))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle")
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
            } else if let content {
                if failed {
                    Label("The server returned a tool error.", systemImage: "exclamationmark.circle")
                        .foregroundStyle(.red)
                }
                if content.isEmpty { Text("Empty response").foregroundStyle(.secondary) }
                ForEach(Array(content.enumerated()), id: \.offset) { _, item in
                    switch item {
                    case let .text(text, _, _):
                        Text(text).textSelection(.enabled)
                    case let .image(data, _, _, _):
                        if let bytes = Data(base64Encoded: data), let image = NSImage(data: bytes) {
                            Image(nsImage: image)
                                .resizable()
                                .scaledToFit()
                                .accessibilityLabel("Tool response image")
                        } else {
                            Text("Image could not be decoded.").foregroundStyle(.secondary)
                        }
                    default:
                        Text(MCPConnection.formattedJSON(item)).textSelection(.enabled)
                    }
                }
            } else {
                Text("Run the tool to see its response.").foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
