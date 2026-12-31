//
//  MCPToolKeys.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/9/26.
//

#if canImport(MCPKit)
import MCPKit

extension Tool.Keys {
    static let focusTab = Tool.Keys.init(
        named: "FocusTab",
        description: "Selects the specified tab, waking it if it is hibernated.",
        icon: "rectangle.on.rectangle",
        parameters: .init(name: "ID", type: "string", description: "ID of the tab to select"),
        required:  "ID"
    )
    static let typeIntoElement = Tool.Keys.init(
        named: "TypeIntoElement",
        description:
        """
        Types into an input, textarea, or editable element using an element ID from `GetElementsOnTab`.
        If this tab is in the background, call `BeginBackgroundTabWork` on it first.
        """,
        icon: "keyboard",
        parameters: .init(name: "ID", type: "string", description: "ID of the tab containing the editable element"),
        .init(name: "mcp-id", type: "string", description: "Element ID returned by GetElementsOnTab for this tab"),
        .init(name: "text", type: "string", description: "The text to type into the element"),
        .init(name: "clearFirst", type: "boolean", description: "True to replace existing text, false to append"),
        .init(name: "pressEnter", type: "boolean", description: "Whether to send Enter key events after typing"),
        required: "ID", "mcp-id", "text", "clearFirst", "pressEnter"
    )
    static let runJavascript = Tool.Keys.init(
        named: "RunJavascript",
        description:
        """
        Evaluates JavaScript in the specified tab's current page and returns the result.
        If this tab is in the background, call `BeginBackgroundTabWork` on it first.
        """,
        icon: "chevron.left.forwardslash.chevron.right",
        parameters: .init(name: "ID", type: "string", description: "ID of the tab where the script will run"),
        .init(name: "javascript", type: "string", description: "JavaScript source to evaluate in the page"),
        required: "ID", "javascript"
    )

    static let getElementsOnTab = Tool.Keys.init(
        named: "GetElementsOnTab",
        description:
        """
        Lists visible interactive elements in the specified tab, including their MCP element IDs.
        If this tab is in the background, call `BeginBackgroundTabWork` on it first.
        """,
        icon: "list.bullet.rectangle",
        parameters: .init(name: "ID", type: "string", description: "ID of the tab to inspect"),
        required: "ID"
    )

    static let clickElementIdOnTab = Tool.Keys.init(
        named: "ClickElementIdOnTab",
        description:
        """
        Clicks an element in the specified tab.
        If this tab is in the background, call `BeginBackgroundTabWork` on it first.
        Use `GetElementsOnTab` on the same tab to find its element ID.
        After navigation or a page update, use `GetElementsOnTab` again before choosing another element.
        """,
        icon: "cursorarrow.click",
        parameters: .init(name: "ID", type: "string", description: "ID of the tab containing the element to click"),
        .init(name: "mcp-id", type: "string", description: "Element ID returned by GetElementsOnTab for this tab"),
        required: "ID", "mcp-id"
    )

    static let listTabs = Tool.Keys.init(
        named: "ListTabs",
        description:
        """
        Lists regular and pinned tabs with their IDs, titles, URLs, and status.
        If `isHibernated` is True, the tab has no page loaded. Call `WakeTabFromHibernation` on it before using it.
        """,
        icon: "square.on.square"
    )

    static let createNewTab = Tool.Keys.init(
        named: "CreateNewTab",
        description:
        """
        Opens a new regular tab for a URL or search query and returns the new tab ID.
        Set `switchTo` to false by default so the user is not interrupted. Use true only if they want to watch or need to sign in.
        When `switchTo` is false, call `BeginBackgroundTabWork` on the returned ID before using the tab.
        """,
        icon: "plus.square",
        parameters: .init(name: "search-text", type: "string", description: "URL to open or query to search for"),
        .init(name: "switchTo", type: "boolean", description: "Whether to select the new tab. Default false; use true only if the user wants to watch or needs to sign in"),
        required: "search-text", "switchTo"
    )

    static let imageForTab = Tool.Keys.init(
        named: "ImageForTab",
        description:
        """
        Captures a PNG screenshot of the specified tab's webpage. Works on background tabs with a loaded page.
        If this tab is in the background, call `BeginBackgroundTabWork` on it first.
        """,
        icon: "camera",
        parameters: .init(name: "ID", type: "string", description: "ID of the tab to capture"),
        required: "ID"
    )

    static let scrollTab = Tool.Keys.init(
        named: "ScrollTab",
        description:
        """
        Scrolls the main document in the specified tab and returns the resulting position and distance moved.
        If this tab is in the background, call `BeginBackgroundTabWork` on it first.
        """,
        icon: "arrow.up.and.down",
        parameters: .init(name: "ID", type: "string", description: "ID of the tab to scroll"),
        .init(name: "direction", type: "string", description: "Scroll direction: up, down, left, or right"),
        .init(name: "amount", type: "number", description: "Distance to scroll in CSS pixels, zero or greater"),
        required: "ID", "direction", "amount"
    )

    static let closeTab = Tool.Keys.init(
        named: "CloseTab",
        description: "Closes a regular tab if at least one other regular tab will remain open.",
        icon: "xmark.circle",
        parameters: .init(name: "tabID", type: "string", description: "ID of the regular tab to close"),
        required: "tabID"
    )

    static let dropFileIntoElement = Tool.Keys.init(
        named: "DropFileIntoElement",
        description:
        """
        Dispatches a simulated file drop on an element in the specified tab. The result reports whether the drop event was dispatched.
        If this tab is in the background, call `BeginBackgroundTabWork` on it first.
        Use `GetElementsOnTab` on the same tab to find the drop target.
        """,
        icon: "document.badge.arrow.up",
        parameters: .init(name: "ID", type: "string", description: "ID of the tab containing the drop target"),
        .init(name: "mcp-id", type: "string", description: "Element ID returned by GetElementsOnTab for this tab"),
        .init(name: "filePath", type: "string", description: "Absolute path to the local file to drop"),
        required: "ID", "mcp-id", "filePath"
    )

    static let beginBackgroundTabWork = Tool.Keys.init(
        named: "BeginBackgroundTabWork",
        description:
        """
        Marks the specified tab as being worked on by an agent, so the user can see in the tab UI that it is in use.
        Without this, the webview may be throttled or suspended, so pages can load incompletely and actions can fail.
        This does not wake a hibernated tab. If `ListTabs` shows `isHibernated: True`, call `WakeTabFromHibernation` first.
        Call this before a series of actions on a tab, and call EndBackgroundTabWork on the same tab when finished.
        """,
        icon: "play.circle",
        parameters: .init(name: "ID", type: "string", description: "ID of the tab to show as being worked on by the agent"),
        required: "ID"
    )

    static let endBackgroundTabWork = Tool.Keys.init(
        named: "EndBackgroundTabWork",
        description:
        """
        Clears the agent-working indicator set by BeginBackgroundTabWork on the specified tab.
        Call this when you are done working in the tab.
        """,
        icon: "stop.circle",
        parameters: .init(name: "ID", type: "string", description: "ID of the tab whose agent-working indicator should be cleared"),
        required: "ID"
    )

    static let isTypingIntoConsoleEnabled = Tool.Keys.init(
        named: "IsTypingIntoConsoleEnabled",
        description: "Checks whether console access is enabled. Must be called before invoking GetConsoleLogs or TypeIntoConsole.",
        icon: "terminal.fill"
    )

    static let getConsoleLogs = Tool.Keys.init(
        named: "GetConsoleLogs",
        description: "Retrieves JavaScript console logs from a specified tab for debugging and inspection. Call IsTypingIntoConsoleEnabled before invoking this tool.",
        icon: "text.alignleft",
        parameters: .init(name: "ID", type: "string", description: "The unique identifier of the tab from which to retrieve JavaScript console logs."),
        required: "ID"
    )

    static let typeIntoConsole = Tool.Keys.init(
        named: "TypeIntoConsole",
        description: """
        Runs JavaScript in the specified tab's console. Call IsTypingIntoConsoleEnabled before invoking this tool.
        This only submits the code. It does not return the code's value or errors, and success does not mean the code ran without errors.
        To see output, print it with console.log, wait a moment, then call GetConsoleLogs.
        Only the first console.log argument is saved, so log one string: console.log("result: " + JSON.stringify(value)).
        Wrap code in try/catch and log the error: try { ... } catch (e) { console.log("error: " + e) }.
        Syntax errors are never logged. If nothing shows up, check the code's syntax.
        """,
        icon: "curlybraces",
        parameters: .init(name: "ID", type: "string", description: "The unique identifier of the tab from which to type into the JavaScript console."),
        .init(name: "JavaScript", type: "string", description: "The JavaScript source code to run. Use console.log with a single string for anything you need to read back."),
        required: "ID", "JavaScript"
    )

    static let isNetworkInspectionEnabled = Tool.Keys.init(
        named: "IsNetworkInspectionEnabled",
        description: "Checks whether network request inspection is enabled and network activity is available for retrieval.",
        icon: "network"
    )

    static let getNetworkRequests = Tool.Keys.init(
        named: "GetNetworkRequests",
        description: "Retrieves captured network requests and their corresponding response statuses from a specified tab. Useful for inspecting API endpoints, diagnosing network failures, and understanding webpage network activity. Requires network inspection to be enabled.",
        icon: "arrow.left.arrow.right",
        parameters: .init(name: "ID", type: "string", description: "the unique identifier of the tab from which to retrieve network requests"),
        required: "ID"
    )

    static let wakeTabFromHibernation = Tool.Keys.init(
        named: "WakeTabFromHibernation",
        description:
        """
        Wakes a hibernated tab by loading its page again, without switching the user to it.
        Call this when `ListTabs` shows `isHibernated: True`. It does nothing if the tab is already awake.
        Then call `BeginBackgroundTabWork` on the tab, and wait until `ListTabs` shows `isLoadingCurrentUrl: false` before using the page.
        """,
        icon: "sunrise",
        parameters: .init(name: "ID", type: "string", description: "The unique identifier of the tab to wake from hibernation."),
        required: "ID"
    )
}
#endif
