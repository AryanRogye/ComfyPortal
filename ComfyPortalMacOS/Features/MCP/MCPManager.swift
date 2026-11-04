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
import AppKit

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
    var getElementsOnPage: (() async throws -> String?)?
    var focusElementOnPage: ((String) async -> Bool)?
    var runJavascript: ((String) async throws -> String?)?
    var typeIntoElement: ((String, String, Bool, Bool) async throws -> String?)?
    var screenshotForTabID: ((String) async -> NSImage?)?
    var scrollFocusedTab: ((String, Double) async throws -> String?)?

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

    private struct ToolParameter {
        let name: String
        let type: String
        let description: String

        nonisolated func createProperty() -> [String: Value] {
            return [
                name: .object([
                    "type": .string(type),
                    "description": .string(description)
                ])
            ]
        }
    }

    private nonisolated func createTool(
        named name: String,
        description: String,
        parameters: ToolParameter...,
        required: String...
    ) -> Tool {

        var properties: MCP.Value
        if parameters.isEmpty {
            properties = .object([:])
        } else {
            properties = .object(
                parameters.reduce(into: [String: MCP.Value]()) { result, parameter in
                    result.merge(parameter.createProperty()) { _, new in new }
                }
            )
        }

        return Tool(
            name: name,
            description: description,
            inputSchema: .object([
                "type": "object",
                "properties": properties,
                "required": .array(required.map{ .string($0) })
            ]),
        )
    }

    public func registerMethodHandlers(for server: Server) async {
        await server.withMethodHandler(ListTools.self) { _ in
            let tools = [
                self.createTool(
                    named: "ListTabs",
                    description: "Get a list of tabs open in ComfyPortal",
                ),
                self.createTool(
                    named: "CreateNewTab",
                    description: "Create New Tab With Search",
                    parameters: .init(name: "search-text", type: "string", description: "text to search for on the new webpage"),
                    required: "search-text"
                ),
                self.createTool(
                    named: "GetElementsOnFocusedPage",
                    description: "Scans the focused webpage and returns a list of interactive HTML elements",
                ),
                self.createTool(
                    named: "ImageForTab",
                    description: "Returns a Image for a tab id",
                    parameters: .init(name: "ID", type: "string", description: "The ID of the tab to get the image for"),
                    required: "ID"
                ),
                self.createTool(
                    named: "RunJavascript",
                    description: "Runs Javascript on the page",
                    parameters: .init(name: "javascript", type: "string", description: "javascript that will run on the page"),
                    required: "javascript"
                ),
                self.createTool(
                    named: "TypeIntoElement",
                    description: "Types text into an input element identified by its mcp-id",
                    parameters: .init(name: "mcp-id", type: "string", description: "The mcp-id of the input element"),
                    .init(name: "text", type: "string", description: "The text to type into the element"),
                    .init(name: "clearFirst", type: "boolean", description: "Whether to clear existing text before typing"),
                    .init(name: "pressEnter", type: "boolean", description: "Whether to press enter after typing text"),
                    required:  "mcp-id", "text", "clearFirst", "pressEnter"
                ),
                self.createTool(
                    named: "ScrollFocusedTab",
                    description: "Scroll the currently focused tab in the direction and amount given",
                    parameters: .init(name: "direction", type: "string", description: "only can be 4 things: 'down', 'up', 'left', 'right'"),
                    .init(name: "amount", type: "number", description: "amount to scroll"),
                    required: "direction", "amount"
                ),
                self.createTool(
                    named: "ClickElementIdOnFocusedPage",
                    description: """
                    Clicks an interactive element on the currently focused webpage.
                    Use GetElementsOnFocusedPage first to discover valid element IDs.
                    The click may trigger navigation, so inspect the page again afterward.
                    """,
                    parameters: .init(name: "mcp-id", type: "string", description: "mcp-id to focus"),
                    required: "mcp-id"
                ),
                self.createTool(
                    named: "FocusTab",
                    description: "Focus a Tab",
                    parameters: .init(name: "ID", type: "string", description: "Tab ID to focus"),
                    required: "ID"
                )
            ]
            return .init(tools: tools)
        }

        await server.withMethodHandler(CallTool.self) { params in
            do {
                switch params.name {
                case "FocusTab":
                    return await self.handleFocusTab(params: params)
                case "TypeIntoElement":
                    return try await self.handleTypeIntoElement(params: params)
                case "RunJavascript":
                    return try await self.handleRunJavascript(params: params)
                case "GetElementsOnFocusedPage":
                    return try await self.handleGetElementsOnFocusedPage(params: params)
                case "ClickElementIdOnFocusedPage":
                    return await self.handleClickElementIdOnFocusedPage(params: params)
                case "ListTabs":
                    return await self.handleListTabs(params: params)
                case "CreateNewTab":
                    return await self.handleCreateNewTab(params: params)
                case "ImageForTab":
                    return await self.handleScreenshotForTabID(params: params)
                case "ScrollFocusedTab":
                    return try await self.handleScrollFocusedTab(params: params)
                default:
                    return .init(
                        content: [.text(text: "Unknown tool", annotations: .none, _meta: .none)],
                        isError: true
                    )
                }
            } catch {
                return .init(
                    content: [.text(text: error.localizedDescription, annotations: .none, _meta: .none)],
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
                    content: [.text(text: "Focused: \(focused ? "True" : "False")", annotations: .none, _meta: .none)],
                    isError: !focused
                )
            } else {
                return .init(
                    content: [.text(text: "Error Focusing", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        } else {
            return paramError(params: "ID")
        }
    }

    // MARK: - TypeIntoElements
    private func handleTypeIntoElement(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let mcp_id = params.arguments?["mcp-id"]?.stringValue,
           let text = params.arguments?["text"]?.stringValue,
           let clearFirst = params.arguments?["clearFirst"]?.boolValue,
           let pressEnter = params.arguments?["pressEnter"]?.boolValue {
            let result = try await self.typeIntoElement?(mcp_id, text, clearFirst, pressEnter)
            if let result {
                return .init(
                    content: [.text(text: result, annotations: .none, _meta: .none)],
                    isError: pageResultFailed(result)
                )
            } else {
                return .init(
                    content: [.text(text: "Error Running Javascript", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        } else {
            return paramError(params: "mcp-id, text, clearFirst, or pressEnter")
        }
    }

    // MARK: - Handle Run Javascript
    private func handleRunJavascript(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let javascript = params.arguments?["javascript"]?.stringValue {
            let result = try await self.runJavascript?(javascript)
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
            return paramError(params: "javascript")
        }
    }

    // MARK: - Get Elements On Focused Page
    private func handleGetElementsOnFocusedPage(params: CallTool.Parameters) async throws -> CallTool.Result {
        let element = try await self.getElementsOnPage?()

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
                    content: [.text(text: "Clicking: \(clicked)", annotations: .none, _meta: .none)],
                    isError: !clicked
                )
            } else {
                return .init(
                    content: [.text(text: "Error Clicking", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        } else {
            return paramError(params: "mcp-id")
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
                    content: [.text(text: "CreatedTab: \(created)", annotations: .none, _meta: .none)],
                    isError: !created
                )
            } else {
                return .init(
                    content: [.text(text: "Error Creating New Tab", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        } else {
            return paramError(params: "search-text")
        }
    }

    private func handleScreenshotForTabID(params: CallTool.Parameters) async -> CallTool.Result {
        if let id = params.arguments?["ID"]?.stringValue {
            let image = await screenshotForTabID?(id)
            if let image {
                if let base64 = image.base64 {
                    return .init(
                        content: [.image(data: base64, mimeType: "image/png", annotations: .none, _meta: .none)]
                    )
                } else {
                    return .init(
                        content: [.text(text: "Error Converting Image Into Base64", annotations: .none, _meta: .none)],
                        isError: true
                    )
                }
            } else {
                return .init(
                    content: [.text(text: "Error Getting Image For Tab: \(id)", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        } else {
            return paramError(params: "ID")
        }
    }

    private func handleScrollFocusedTab(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let direction = params.arguments?["direction"]?.stringValue,
           let amount = params.arguments?["amount"]?.doubleValue
            ?? params.arguments?["amount"]?.intValue.map({ Double($0) }) {
            let result = try await scrollFocusedTab?(direction, amount)

            if let result {
                return .init(
                    content: [.text(text: "Scroll Result: \(result)", annotations: .none, _meta: .none)],
                    isError: pageResultFailed(result)
                )
            } else {
                return .init(
                    content: [.text(text: "Error Scrolling Tab", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        } else {
            return paramError(params: "direction amount")
        }
    }

    private func pageResultFailed(_ result: String) -> Bool {
        guard let data = result.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return true
        }
        return object["success"] as? Bool != true
    }

    private func paramError(params: String) -> CallTool.Result {
        return .init(
            content: [.text(text: "Error Finding \(params) in Params", annotations: .none, _meta: .none)],
            isError: true
        )
    }
}
