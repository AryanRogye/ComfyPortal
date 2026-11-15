//
//  MCPTool.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/4/26.
//

import MCP

enum MCPTool: String, CaseIterable {
    case FocusTab
    case TypeIntoElement
    case RunJavascript
    case GetElementsOnFocusedPage
    case ClickElementIdOnFocusedPage
    case ListTabs
    case CreateNewTab
    case ImageForTab
    case ScrollFocusedTab
    case CloseTab
    case DropFileIntoElement

    public nonisolated static var allTools: [MCP.Tool] {
        return Self.allCases.map(\.tool)
    }

    var icon: String {
        switch self {
        case .FocusTab:
            "rectangle.on.rectangle"

        case .TypeIntoElement:
            "keyboard"

        case .RunJavascript:
            "chevron.left.forwardslash.chevron.right"

        case .GetElementsOnFocusedPage:
            "list.bullet.rectangle"

        case .ClickElementIdOnFocusedPage:
            "cursorarrow.click"

        case .ListTabs:
            "square.on.square"

        case .CreateNewTab:
            "plus.square"

        case .ImageForTab:
            "camera"

        case .ScrollFocusedTab:
            "arrow.up.and.down"

        case .CloseTab:
            "xmark.circle"
        case .DropFileIntoElement:
            "document.badge.arrow.up"
        }
    }

    nonisolated var description: String {
        switch self {
        case .FocusTab:
            "Focus a Tab"
        case .TypeIntoElement:
            "Types text into an input element identified by its mcp-id"
        case .RunJavascript:
            "Runs Javascript on the page"
        case .GetElementsOnFocusedPage:
            "Scans the focused webpage and returns a list of interactive HTML elements"
        case .ClickElementIdOnFocusedPage:
            """
            Clicks an interactive element on the currently focused webpage.
            Use GetElementsOnFocusedPage first to discover valid element IDs.
            The click may trigger navigation, so inspect the page again afterward.
            """
        case .ListTabs:
            "Get a list of tabs open in ComfyPortal"
        case .CreateNewTab:
            "Create New Tab With Search. Returns the ID of the new tab"
        case .ImageForTab:
            "Returns a Image for a tab id"
        case .ScrollFocusedTab:
            "Scroll the currently focused tab in the direction and amount given"
        case .CloseTab:
            "Closes the tab with the given ID. The tab will not close if it's the last tab."
        case .DropFileIntoElement:
            """
            Attaches a local file to a webpage element by simulating a drag-and-drop event. Requires 
            an MCP element ID and an absolute local file path. Useful for uploading documents, images, 
            and other files without opening a native file picker. Returns whether the drop event was successfully dispatched
            """
        }
    }

    nonisolated var tool: MCP.Tool {
        switch self {
        case .FocusTab:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "ID", type: "string", description: "Tab ID to focus"),
                required: "ID"
            )
        case .TypeIntoElement:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "mcp-id", type: "string", description: "The mcp-id of the input element"),
                .init(name: "text", type: "string", description: "The text to type into the element"),
                .init(name: "clearFirst", type: "boolean", description: "Whether to clear existing text before typing"),
                .init(name: "pressEnter", type: "boolean", description: "Whether to press enter after typing text"),
                required:  "mcp-id", "text", "clearFirst", "pressEnter"
            )
        case .RunJavascript:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "javascript", type: "string", description: "javascript that will run on the page"),
                required: "javascript"
            )
        case .GetElementsOnFocusedPage:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
            )
        case .ClickElementIdOnFocusedPage:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "mcp-id", type: "string", description: "mcp-id to focus"),
                required: "mcp-id"
            )
        case .ListTabs:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
            )
        case .CreateNewTab:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "search-text", type: "string", description: "text to search for on the new webpage"),
                required: "search-text"
            )
        case .ImageForTab:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "ID", type: "string", description: "The ID of the tab to get the image for"),
                required: "ID"
            )
        case .ScrollFocusedTab:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "direction", type: "string", description: "only can be 4 things: 'down', 'up', 'left', 'right'"),
                .init(name: "amount", type: "number", description: "amount to scroll"),
                required: "direction", "amount"
            )
        case .CloseTab:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "tabID", type: "string", description: "the id of the regular tab to close"),
                required: "tabID"
            )
        case .DropFileIntoElement:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "mcp-id", type: "string", description: "the mcp id on which to drop the file in"),
                .init(name: "filePath", type: "string", description: "the file to drop onto the mcp-id, required to be a valid and full path"),
                required: "mcp-id", "filePath")
        }
    }
}
