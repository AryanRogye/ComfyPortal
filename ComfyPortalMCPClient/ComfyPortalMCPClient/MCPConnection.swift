import Foundation
import MCP
import Observation

@Observable
@MainActor
final class MCPConnection {
    var tools: [Tool] = []
    var serverName: String?
    var isBusy = false
    var errorMessage: String?
    @ObservationIgnored private var client: Client?

    func connect(endpoint: String, token: String) async {
        guard !isBusy else { return }
        isBusy = true
        errorMessage = nil
        defer { isBusy = false }

        if let client { await client.disconnect() }
        client = nil
        tools = []
        serverName = nil

        guard let url = URL(string: endpoint.trimmingCharacters(in: .whitespacesAndNewlines)),
              ["http", "https"].contains(url.scheme), url.host != nil else {
            errorMessage = "Enter a valid HTTP or HTTPS endpoint."
            return
        }

        let bearerToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        let transport = HTTPClientTransport(endpoint: url, configuration: configuration, streaming: false) { request in
            var request = request
            if !bearerToken.isEmpty {
                request.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
            }
            return request
        }

        let client = Client(name: "ComfyPortalMCPClient", version: "1.0")
        do {
            let connection = try await client.connect(transport: transport)
            var discoveredTools: [Tool] = []
            var cursor: String?
            repeat {
                let page = try await client.listTools(cursor: cursor)
                discoveredTools.append(contentsOf: page.tools)
                cursor = page.nextCursor
            } while cursor != nil

            tools = discoveredTools.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            serverName = connection.serverInfo.name
            self.client = client
        } catch {
            await client.disconnect()
            errorMessage = error.localizedDescription
        }
    }

    func disconnect() async {
        guard !isBusy else { return }
        isBusy = true
        await client?.disconnect()
        client = nil
        serverName = nil
        tools = []
        errorMessage = nil
        isBusy = false
    }

    func call(tool: String, arguments: String) async throws -> (content: [Tool.Content], isError: Bool?) {
        guard let client else { throw ClientError.disconnected }
        let values: [String: Value]
        do {
            values = try JSONDecoder().decode([String: Value].self, from: Data(arguments.utf8))
        } catch {
            throw ClientError.invalidArguments
        }

        let result: (content: [Tool.Content], isError: Bool?) = try await client.callTool(name: tool, arguments: values)
        return result
    }

    static func formattedJSON(_ value: some Encodable) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(value) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    private enum ClientError: LocalizedError {
        case disconnected
        case invalidArguments

        var errorDescription: String? {
            switch self {
            case .disconnected: "Connect to an MCP server before calling a tool."
            case .invalidArguments: "Arguments must be a valid JSON object."
            }
        }
    }
}
