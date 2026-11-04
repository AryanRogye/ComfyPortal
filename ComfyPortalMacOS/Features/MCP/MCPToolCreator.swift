//
//  MCPToolCreator.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/4/26.
//

import MCP

enum MCPToolCreator {
    public struct ToolParameter {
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

    public nonisolated static func createTool(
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
}
