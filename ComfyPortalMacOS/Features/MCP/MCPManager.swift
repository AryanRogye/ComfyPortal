//
//  MCPManager.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/1/26.
//

import Foundation
import MCP
import Defaults
import LoggingCore
import Hummingbird
import HTTPTypes

@Observable
@MainActor
final class MCPManager {

    var isEnabled: Bool = Defaults[.enableMCPServer] {
        didSet {
            Defaults[.enableMCPServer] = isEnabled

            if isEnabled {
                startServer()
            } else {
                stopServer()
            }
        }
    }

    var mcpIP: String = Defaults[.mcpIP] {
        didSet {
            guard oldValue != mcpIP else { return }
            Defaults[.mcpIP] = mcpIP

            if isEnabled {
                stopServer {
                    guard self.isEnabled else { return }
                    self.startServer()
                }
            }
        }
    }

    var mcpPort: Int = Defaults[.mcpPort] {
        didSet {
            guard oldValue != mcpPort else { return }
            Defaults[.mcpPort] = mcpPort

            if isEnabled {
                stopServer {
                    guard self.isEnabled else { return }
                    self.startServer()
                }
            }
        }
    }

    var startServerTask: Task<Void, Never>?
    var stopServerTask: Task<Void, Never>?
    var server: Server?
    var applicationServer: Application<RouterResponder<BasicRequestContext>>?

    var error: String?

    var onListTabs: (() -> [String])?

    init() {
        if isEnabled {
            startServer()
        }
    }

    public func startServer() {
        guard isEnabled else { return }
        guard startServerTask == nil else { return }
        guard server == nil else { return }
        guard applicationServer == nil else { return }

        self.error = nil
        LoggingCore.shared.log("Starting MCP Server", category: "MCP")

        server = Server(
            name: "ComfyPortalMCP",
            version: "1.0.0",
            capabilities: .init(
                logging: .init(),
                resources: .init(subscribe: true, listChanged: true),
                tools: .init(listChanged: true)
            )
        )

        let transport = StatelessHTTPServerTransport()
        let router = Router()
        router.registerMCP(with: transport)

        applicationServer = Application(
            router: router,
            configuration: .init(address: .hostname(mcpIP, port: mcpPort))
        )

        guard let server else { return }
        guard let applicationServer else { return }

        startServerTask = Task {
            do {
                await registerMethodHandlers(for: server)

                try await server.start(transport: transport)
                LoggingCore.shared.log("Started MCP Server", category: "MCP")

                do {
                    LoggingCore.shared.log("Started HTTP Server", category: "MCP")
                    try await applicationServer.runService()
                } catch {
                    self.error = "HTTP server failed: \(String(reflecting: error))"
                    LoggingCore.shared.log("HTTP server failed: \(String(reflecting: error))", category: "MCP")
                }
            } catch {
                self.error = "Error Starting Server: \(String(reflecting: error))"
                LoggingCore.shared.log("Error Starting Server: \(String(reflecting: error))", category: "MCP")
            }
        }
    }

    public func stopServer(completionHandler: @escaping () -> Void = {}) {
        let runningTask = startServerTask
        let runningServer = server

        startServerTask = nil
        server = nil
        applicationServer = nil

        runningTask?.cancel()

        stopServerTask = Task {
            await runningServer?.stop()
            await runningTask?.value

            completionHandler()
            LoggingCore.shared.log(
                "Stopped MCP and HTTP servers",
                category: "MCP"
            )
        }
    }
}

extension MCPManager {
    public func registerMethodHandlers(for server: Server) async {
        await server.withMethodHandler(ListTools.self) { _ in
            let tools = [
                Tool(
                    name: "ListTabs",
                    description: "Get a list of tabs open in ComfyPortal",
                    inputSchema: .object([:]),
                )
            ]
            return .init(tools: tools)
        }
        await server.withMethodHandler(CallTool.self) { params in
            switch params.name {
            case "ListTabs":
                let tabs = await MainActor.run {
                    self.onListTabs?() ?? []
                }

                if tabs.isEmpty {
                    return .init(
                        content: [
                            .text(text: "Tabs is empty.", annotations: .none, _meta: .none)
                        ],
                        isError: false
                    )
                } else {
                    let content: [Tool.Content] = tabs.map {
                        .text(text: $0, annotations: .none, _meta: .none)
                    }
                    return .init(
                        content: content,
                        isError: false
                    )
                }
            default:
                return .init(
                    content: [.text(text: "Unknown tool", annotations: .none, _meta: .none)]
                )
            }
        }

    }
}
