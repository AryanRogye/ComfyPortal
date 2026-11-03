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
                error = nil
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

    var bearerToken: String?

    var startServerTask: Task<Void, Never>?
    var stopServerTask: Task<Void, Never>?
    var server: Server?
    var applicationServer: Application<RouterResponder<BasicRequestContext>>?

    var error: String?
    var bearerError: String?

    var onListTabs: (() -> [String])?
    var onSearchNewTab: ((String) -> Bool)?
    var onFocusTab: ((String) -> Bool)?
    var getElementsOnPage: (() async -> String?)?
    var focusElementOnPage: ((String) async -> Bool)?
    var runJavascript: ((String) async -> String?)?
    var typeIntoElement: ((String, String, Bool, Bool) async -> String?)?

    init() {
        self.bearerToken = MCPTokenStore.load()
        if isEnabled {
            startServer()
        }
    }

    public func startServer() {
        guard isEnabled else { return }
        guard startServerTask == nil else { return }
        guard server == nil else { return }
        guard applicationServer == nil else { return }

        if bearerToken == nil {
            do {
                self.bearerToken = try generateBearerToken()
                self.bearerError = nil
            } catch {
                self.error = "Error Starting Server: \(error.localizedDescription)"
                return
            }
        }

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
        router.registerMCP(with: transport) { [weak self] in
            await self?.bearerToken
        }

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
                // Stateless HTTP clients initialize independently, including on reconnect.
                // The SDK's default handler only accepts one initialization per Server.
                let capabilities = await server.capabilities
                await server.withMethodHandler(Initialize.self) { params in
                    Initialize.Result(
                        protocolVersion: MCP.Version.supported.contains(params.protocolVersion)
                            ? params.protocolVersion : MCP.Version.latest,
                        capabilities: capabilities,
                        serverInfo: Server.Info(name: "ComfyPortalMCP", version: "1.0.0")
                    )
                }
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

    private func generateBearerToken() throws -> String {
        return try MCPTokenStore.generateBearerToken()
    }

    public func loadNewBearerToken() {
        do {
            self.bearerToken = try MCPTokenStore.generateBearerToken()
            self.bearerError = nil
        } catch {
            self.bearerError = error.localizedDescription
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
                    inputSchema: .object(["type": "object", "properties": .object([:])]),
                ),
                Tool(
                    name: "CreateNewTab",
                    description: "Create New Tab With Search",
                    inputSchema: .object([
                        "type": "object",
                        "properties": .object([
                            "search-text": .object([
                                "type": "string",
                                "description": "text to search for on the new webpage"
                            ])
                        ]),
                        "required": ["search-text"]
                    ])
                ),
                Tool(
                    name: "GetElementsOnFocusedPage",
                    description: "Scans the focused webpage and returns a list of interactive HTML elements",
                    inputSchema: .object(["type": "object", "properties": .object([:])])
                ),
                Tool(
                    name: "RunJavascript",
                    description: "Runs Javascript on the page",
                    inputSchema: .object([
                        "type": "object",
                        "properties": .object([
                            "javascript": .object([
                                "type": "string",
                                "description": "javascript that will run on the page"
                            ])
                        ]),
                        "required": ["javascript"]
                    ])
                ),
                Tool(
                    name: "TypeIntoElement",
                    description: "Types text into an input element identified by its mcp-id",
                    inputSchema: .object([
                        "type": "object",
                        "properties": .object([
                            "mcp-id": .object([
                                "type": "string",
                                "description": "The mcp-id of the input element"
                            ]),
                            "text": .object([
                                "type": "string",
                                "description": "The text to type into the element"
                            ]),
                            "clearFirst": .object([
                                "type": "boolean",
                                "description": "Whether to clear existing text before typing"
                            ]),
                            "pressEnter": .object([
                                "type": "boolean",
                                "description": "Whether to press enter after typing text"
                            ])
                        ]),
                        "required": .array([
                            "mcp-id",
                            "text",
                            "clearFirst",
                            "pressEnter"
                        ])
                    ])
                ),
                Tool(
                    name: "ClickElementIdOnFocusedPage",
                    description: """
                    Clicks an interactive element on the currently focused webpage.
                    Use GetElementsOnFocusedPage first to discover valid element IDs.
                    The click may trigger navigation, so inspect the page again afterward.
                    """,
                    inputSchema: .object([
                        "type": "object",
                        "properties": .object([
                            "mcp-id": .object([
                                "type": "string",
                                "description": "mcp-id to focus"
                            ])
                        ]),
                        "required": ["mcp-id"]
                    ])
                ),
                Tool(
                    name: "FocusTab",
                    description: "Focus a Tab",
                    inputSchema: .object([
                        "type": "object",
                        "properties": .object([
                            "ID": .object([
                                "type": "string",
                                "description": "Tab ID to focus"
                            ])
                        ]),
                        "required": ["ID"]
                    ])
                )
            ]
            return .init(tools: tools)
        }

        await server.withMethodHandler(CallTool.self) { params in
            switch params.name {
            case "FocusTab":
                return await self.handleFocusTab(params: params)
            case "TypeIntoElement":
                return await self.handleTypeIntoElement(params: params)
            case "RunJavascript":
                return await self.handleRunJavascript(params: params)
            case "GetElementsOnFocusedPage":
                return await self.handleGetElementsOnFocusedPage(params: params)
            case "ClickElementIdOnFocusedPage":
                return await self.handleClickElementIdOnFocusedPage(params: params)
            case "ListTabs":
                return await self.handleListTabs(params: params)
            case "CreateNewTab":
                return await self.handleCreateNewTab(params: params)
            default:
                return .init(
                    content: [.text(text: "Unknown tool", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        }
    }
}

extension MCPManager {

    // MARK: - FocusTab
    private func handleFocusTab(params: CallTool.Parameters) async -> CallTool.Result {
        if let id = params.arguments?["ID"]?.stringValue {
            let focused = await MainActor.run {
                self.onFocusTab?(id)
            }
            if let focused {
                return .init(
                    content: [.text(text: "Focused: \(focused ? "True" : "False")", annotations: .none, _meta: .none)]
                )
            } else {
                return .init(
                    content: [.text(text: "Error Focusing", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        } else {
            return .init(
                content: [.text(text: "Error Focusing Couldnt Find ID In Params", annotations: .none, _meta: .none)],
                isError: true
            )
        }
    }

    // MARK: - TypeIntoElements
    private func handleTypeIntoElement(params: CallTool.Parameters) async -> CallTool.Result {
        if let mcp_id = params.arguments?["mcp-id"]?.stringValue,
           let text = params.arguments?["text"]?.stringValue,
           let clearFirst = params.arguments?["clearFirst"]?.boolValue,
           let pressEnter = params.arguments?["pressEnter"]?.boolValue {
            let result = await self.typeIntoElement?(mcp_id, text, clearFirst, pressEnter)
            if let result {
                return .init(
                    content: [.text(text: result, annotations: .none, _meta: .none)],
                )
            } else {
                return .init(
                    content: [.text(text: "Error Running Javascript", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        } else {
            return .init(
                content: [.text(text: "Error Finding mcp-id, text, clearFirst, or pressEnter in Params", annotations: .none, _meta: .none)],
                isError: true
            )
        }
    }

    // MARK: - Handle Run Javascript
    private func handleRunJavascript(params: CallTool.Parameters) async -> CallTool.Result {
        if let javascript = params.arguments?["javascript"]?.stringValue {
            let result = await self.runJavascript?(javascript)
            if let result {
                return .init(
                    content: [.text(text: result, annotations: .none, _meta: .none)],
                )
            } else {
                return .init(
                    content: [.text(text: "Error Running Javascript", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        } else {
            return .init(
                content: [.text(text: "Error Finding Javascript In Params", annotations: .none, _meta: .none)],
                isError: true
            )
        }
    }

    // MARK: - Get Elements On Focused Page
    private func handleGetElementsOnFocusedPage(params: CallTool.Parameters) async -> CallTool.Result {
        let element = await self.getElementsOnPage?()

        if let element {
            return .init(
                content: [.text(text: element, annotations: .none, _meta: .none)]
            )
        } else {
            return .init(
                content: [.text(text: "Error Getting Elements On Focused Page", annotations: .none, _meta: .none)],
                isError: true
            )
        }
    }

    // MARK: - Click Element ID On Focused Page
    private func handleClickElementIdOnFocusedPage(params: CallTool.Parameters) async -> CallTool.Result {
        if let mcp_id = params.arguments?["mcp-id"]?.stringValue {
            let clicked = await self.focusElementOnPage?(mcp_id)

            if let clicked {
                return .init(
                    content: [.text(text: "Clicking: \(clicked)", annotations: .none, _meta: .none)]
                )
            } else {
                return .init(
                    content: [.text(text: "Error Clicking", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        } else {
            return .init(
                content: [.text(text: "Error Focusing Couldnt Find mcp-id In Params", annotations: .none, _meta: .none)],
                isError: true
            )
        }
    }

    // MARK: - List Tabs
    private func handleListTabs(params: CallTool.Parameters) async -> CallTool.Result {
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
    }

    // MARK: - Create New Tab
    private func handleCreateNewTab(params: CallTool.Parameters) async -> CallTool.Result {
        if let search = params.arguments?["search-text"]?.stringValue {
            let created = await MainActor.run {
                self.onSearchNewTab?(search)
            }

            if let created {
                return .init(
                    content: [.text(text: "CreatedTab: \(created)", annotations: .none, _meta: .none)]
                )
            } else {
                return .init(
                    content: [.text(text: "Error Creating New Tab", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        } else {
            return .init(
                content: [.text(text: "Error Finding search-text in Params", annotations: .none, _meta: .none)],
                isError: true
            )
        }
    }
}
