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
    var onSearchNewTab: ((String, Bool) -> WebViewModel?)?
    var onFocusTab: ((String) -> Bool)?
    var getElementsOnTab: ((String) async throws -> String?)?
    var clickElementOnTab: ((String, String) async -> Bool)?
    var runJavascript: ((String, String) async throws -> String?)?
    var typeIntoElement: ((String, String, String, Bool, Bool) async throws -> String?)?
    var screenshotForTabID: ((String) async -> NSImage?)?
    var scrollTab: ((String, String, Double) async throws -> String?)?
    var onDropFileIntoMCPId: ((String, String, String) async throws -> Bool)?
    var onBeginBackgroundTabWork: ((String) throws -> Void)?
    var onEndBackgroundTabWork: ((String) throws -> Void)?

    var closeTab: ((String) throws -> Void)?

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
            instructions: """
            # ComfyPortalMCP controls the user's browser.

            Open new tabs in the background by default so you don't interrupt the
            user. Use a foreground tab only if they want to watch or need to sign in.

            Before reading or interacting with a background tab, you MUST call
            `BeginBackgroundTabWork` on it. Without this, the webview may be throttled
            or suspended, so pages can load incompletely and actions can fail.
            """,
            capabilities: .init(
                logging: .init(),
                resources: .init(subscribe: true, listChanged: true),
                tools: .init(listChanged: true)
            ),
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
            let tools = MCPTool.allTools
            return .init(tools: tools)
        }

        await server.withMethodHandler(CallTool.self) { params in

            guard let tool = MCPTool(rawValue: params.name) else {
                return .init(
                    content: [.text(
                        text: "Unknown tool",
                        annotations: .none,
                        _meta: .none
                    )],
                    isError: true
                )
            }

            do {
                switch tool {
                case .FocusTab:
                    return await self.handleFocusTab(params: params)
                case .TypeIntoElement:
                    return try await self.handleTypeIntoElement(params: params)
                case .RunJavascript:
                    return try await self.handleRunJavascript(params: params)
                case .GetElementsOnTab:
                    return try await self.handleGetElementsOnTab(params: params)
                case .ClickElementIdOnTab:
                    return await self.handleClickElementIdOnTab(params: params)
                case .ListTabs:
                    return await self.handleListTabs(params: params)
                case .CreateNewTab:
                    return await self.handleCreateNewTab(params: params)
                case .ImageForTab:
                    return await self.handleScreenshotForTabID(params: params)
                case .ScrollTab:
                    return try await self.handleScrollTab(params: params)
                case .CloseTab:
                    return try await self.handleCloseTab(params: params)
                case .DropFileIntoElement:
                    return try await self.handleDropFileIntoElement(params: params)
                case .BeginBackgroundTabWork:
                    return try await self.handleBeginBackgroundTabWork(params: params)
                case .EndBackgroundTabWork:
                    return try await self.handleEndBackgroundTabWork(params: params)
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
        if let tabID = params.arguments?["ID"]?.stringValue,
           let mcp_id = params.arguments?["mcp-id"]?.stringValue,
           let text = params.arguments?["text"]?.stringValue,
           let clearFirst = params.arguments?["clearFirst"]?.boolValue,
           let pressEnter = params.arguments?["pressEnter"]?.boolValue {
            let result = try await self.typeIntoElement?(tabID, mcp_id, text, clearFirst, pressEnter)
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
            return paramError(params: "ID, mcp-id, text, clearFirst, or pressEnter")
        }
    }

    // MARK: - Handle Run Javascript
    private func handleRunJavascript(params: CallTool.Parameters) async throws -> CallTool.Result {
        if  let tabID = params.arguments?["ID"]?.stringValue,
            let javascript = params.arguments?["javascript"]?.stringValue {
            let result = try await self.runJavascript?(tabID, javascript)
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
            return paramError(params: "ID, javascript")
        }
    }

    // MARK: - Get Elements On Focused Page
    private func handleGetElementsOnTab(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let tabID = params.arguments?["ID"]?.stringValue {
            let element = try await self.getElementsOnTab?(tabID)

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
        } else {
            return paramError(params: "ID")
        }
    }

    // MARK: - Click Element ID On Focused Page
    /// TODO: Change
    private func handleClickElementIdOnTab(params: CallTool.Parameters) async -> CallTool.Result {
        if let tabID = params.arguments?["ID"]?.stringValue,
            let mcp_id = params.arguments?["mcp-id"]?.stringValue {
            let clicked = await self.clickElementOnTab?(tabID, mcp_id)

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
            return paramError(params: "ID, mcp-id")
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
        if let search = params.arguments?["search-text"]?.stringValue,
           let switchTo = params.arguments?["switchTo"]?.boolValue {
            let webViewModel = await MainActor.run {
                self.onSearchNewTab?(search, switchTo)
            }

            if let webViewModel {
                return .init(
                    content: [.text(text: "Created Tab With ID: \(webViewModel.id)", annotations: .none, _meta: .none)],
                )
            } else {
                return .init(
                    content: [.text(text: "Error Creating New Tab", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        } else {
            return paramError(params: "search-text, switchTo")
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

    private func handleScrollTab(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let direction = params.arguments?["direction"]?.stringValue,
           let tabID = params.arguments?["ID"]?.stringValue,
           let amount = params.arguments?["amount"]?.doubleValue
            ?? params.arguments?["amount"]?.intValue.map({ Double($0) }) {
            let result = try await scrollTab?(tabID, direction, amount)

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
            return paramError(params: "ID direction amount")
        }
    }

    private func handleCloseTab(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let tabID = params.arguments?["tabID"]?.stringValue {
            try closeTab?(tabID)
            return .init(
                content: [.text(text: "Closed Tab", annotations: .none, _meta: .none)],
                isError: false
            )
        } else {
            return paramError(params: "tabID")
        }
    }

    private func handleDropFileIntoElement(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let tabID = params.arguments?["ID"]?.stringValue,
            let mcpId = params.arguments?["mcp-id"]?.stringValue,
           let filePath = params.arguments?["filePath"]?.stringValue {
            let dropped = try await onDropFileIntoMCPId?(tabID, mcpId, filePath)

            if let dropped {
                return .init(
                    content: [.text(text: "Dropped File Result: \(dropped)", annotations: .none, _meta: .none)],
                    isError: !dropped
                )
            } else {
                return .init(
                    content: [.text(text: "Error Dropping File", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        } else {
            return paramError(params: "ID, mcp-id, filePath")
        }
    }

    private func handleBeginBackgroundTabWork(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let tabID = params.arguments?["ID"]?.stringValue {
            try onBeginBackgroundTabWork?(tabID)
            return .init(
                content: [.text(text: "Marked Background", annotations: .none, _meta: .none)]
            )
        } else {
            return paramError(params: "ID")
        }
    }

    private func handleEndBackgroundTabWork(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let tabID = params.arguments?["ID"]?.stringValue {
            try onEndBackgroundTabWork?(tabID)
            return .init(
                content: [.text(text: "Marked Background", annotations: .none, _meta: .none)]
            )
        } else {
            return paramError(params: "ID")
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
