//
//  MCPTool.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/4/26.
//

import MCP

enum MCPTool: String, CaseIterable {
    /// Actions
    case FocusTab
    case CloseTab
    case CreateNewTab
    case BeginBackgroundTabWork
    case EndBackgroundTabWork

    /// Information
    case ListTabs

    /// Runs On Background
    case DropFileIntoElement
    case ScrollTab
    case ImageForTab
    case ClickElementIdOnTab
    case GetElementsOnTab
    case RunJavascript
    case TypeIntoElement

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

        case .GetElementsOnTab:
            "list.bullet.rectangle"

        case .ClickElementIdOnTab:
            "cursorarrow.click"

        case .ListTabs:
            "square.on.square"

        case .CreateNewTab:
            "plus.square"

        case .ImageForTab:
            "camera"

        case .ScrollTab:
            "arrow.up.and.down"

        case .CloseTab:
            "xmark.circle"
        case .DropFileIntoElement:
            "document.badge.arrow.up"
        case .BeginBackgroundTabWork:
            "play.circle"
        case .EndBackgroundTabWork:
            "stop.circle"
        }
    }

    nonisolated var description: String {
        switch self {
        case .FocusTab:
            "Selects the specified tab, waking it if it is hibernated."
        case .TypeIntoElement:
            "Types into an input, textarea, or editable element using an element ID from GetElementsOnTab. Works on background tabs."
        case .RunJavascript:
            "Evaluates JavaScript in the specified tab's current page and returns the result. Works on background tabs."
        case .GetElementsOnTab:
            "Lists visible interactive elements in the specified tab, including their MCP element IDs. Works on background tabs."
        case .ClickElementIdOnTab:
            """
            Clicks an element in the specified tab, including background tabs. Use GetElementsOnTab on the same tab to find its element ID.
            After navigation or a page update, use GetElementsOnTab again before choosing another element.
            """
        case .ListTabs:
            "Lists regular and pinned tabs with their IDs, titles, URLs, and status."
        case .CreateNewTab:
            "Opens and selects a new regular tab for a URL or search query and returns the new tab ID."
        case .ImageForTab:
            "Captures a PNG screenshot of the specified tab's webpage. Works on background tabs with a loaded page."
        case .ScrollTab:
            "Scrolls the main document in the specified tab and returns the resulting position and distance moved. Works on background tabs."
        case .CloseTab:
            "Closes a regular tab if at least one other regular tab will remain open."
        case .DropFileIntoElement:
            """
            Dispatches a simulated file drop on an element in the specified tab, including background tabs.
            Use GetElementsOnTab on the same tab to find the drop target. The result reports whether the drop event was dispatched.
            """
        case .BeginBackgroundTabWork:
            """
            Marks the specified tab as being worked on by an agent, so the user can see in the tab UI that it is in use.
            Call this before a series of actions on a tab, and call EndBackgroundTabWork on the same tab when finished.
            """
        case .EndBackgroundTabWork:
            """
            Clears the agent-working indicator set by BeginBackgroundTabWork on the specified tab.
            Call this when you are done working in the tab.
            """
        }
    }

    nonisolated var tool: MCP.Tool {
        switch self {
        case .FocusTab:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "ID", type: "string", description: "ID of the tab to select"),
                required: "ID"
            )
        case .TypeIntoElement:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "ID", type: "string", description: "ID of the tab containing the editable element"),
                .init(name: "mcp-id", type: "string", description: "Element ID returned by GetElementsOnTab for this tab"),
                .init(name: "text", type: "string", description: "The text to type into the element"),
                .init(name: "clearFirst", type: "boolean", description: "True to replace existing text, false to append"),
                .init(name: "pressEnter", type: "boolean", description: "Whether to send Enter key events after typing"),
                required: "ID", "mcp-id", "text", "clearFirst", "pressEnter"
            )
        case .RunJavascript:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "ID", type: "string", description: "ID of the tab where the script will run"),
                .init(name: "javascript", type: "string", description: "JavaScript source to evaluate in the page"),
                required: "ID", "javascript"
            )
        case .GetElementsOnTab:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "ID", type: "string", description: "ID of the tab to inspect"),
                required: "ID"
            )
        case .ClickElementIdOnTab:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "ID", type: "string", description: "ID of the tab containing the element to click"),
                .init(name: "mcp-id", type: "string", description: "Element ID returned by GetElementsOnTab for this tab"),
                required: "ID", "mcp-id"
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
                parameters: .init(name: "search-text", type: "string", description: "URL to open or query to search for"),
                .init(name: "switchTo", type: "boolean", description: "if we should switch to the new tab after opening"),
                required: "search-text", "switchTo"
            )
        case .ImageForTab:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "ID", type: "string", description: "ID of the tab to capture"),
                required: "ID"
            )
        case .ScrollTab:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "ID", type: "string", description: "ID of the tab to scroll"),
                .init(name: "direction", type: "string", description: "Scroll direction: up, down, left, or right"),
                .init(name: "amount", type: "number", description: "Distance to scroll in CSS pixels, zero or greater"),
                required: "ID", "direction", "amount"
            )
        case .CloseTab:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "tabID", type: "string", description: "ID of the regular tab to close"),
                required: "tabID"
            )
        case .DropFileIntoElement:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "ID", type: "string", description: "ID of the tab containing the drop target"),
                .init(name: "mcp-id", type: "string", description: "Element ID returned by GetElementsOnTab for this tab"),
                .init(name: "filePath", type: "string", description: "Absolute path to the local file to drop"),
                required: "ID", "mcp-id", "filePath"
            )
        case .BeginBackgroundTabWork:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "ID", type: "string", description: "ID of the tab to show as being worked on by the agent"),
                required: "ID"
            )
        case .EndBackgroundTabWork:
            MCPToolCreator.createTool(
                named: self.rawValue,
                description: self.description,
                parameters: .init(name: "ID", type: "string", description: "ID of the tab whose agent-working indicator should be cleared"),
                required: "ID"
            )
        }
    }
}
