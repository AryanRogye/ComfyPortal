//
//  AppCoordinator.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import AppKit
import Foundation
import SwiftUI
import os
import Defaults
#if canImport(MCPKit)
import MCPKit
#else
@Observable
@MainActor
final class MCPManager {}
#endif


@MainActor
class AppCoordinator {

    private let shortcuts : Shortcuts
    private let tabManager : TabManager
    private let profileManager : ProfileManager
    private let faviconService : FaviconService
    private let comfyPortalVM : ComfyPortalViewModel
    private let passwordManager : PasswordManager
    private let blockedStatsStore: BlockStatsStore
    private let webDownloadManager: WebDownloadManager
    private let mcpManager: MCPManager
    public let whatsNewManager: WhatsNewManager
    private let defaultsManager: DefaultsManager
    private let updateController: UpdateController
    private let windowCoordinator = WindowCoordinator()

    var mainWindowID: UUID?
    lazy var onboardingID = UUID().uuidString
    lazy var onboardingWindow: NSWindow? = nil
    var windows: [UUID: NSWindow] = [:]

    init(
        shortcuts : Shortcuts,
        tabManager : TabManager,
        profileManager : ProfileManager,
        faviconService : FaviconService,
        comfyPortalVM : ComfyPortalViewModel,
        passwordManager : PasswordManager,
        blockedStatsStore: BlockStatsStore,
        webDownloadManager: WebDownloadManager,
        mcpManager: MCPManager,
        analyticsManager: AnalyticsManager,
        whatsNewManager: WhatsNewManager,
        updateController: UpdateController,
        defaultsManager: DefaultsManager,
        thenLoad url: URL
    ) {
        self.shortcuts = shortcuts
        self.tabManager = tabManager
        self.profileManager = profileManager
        self.faviconService = faviconService
        self.comfyPortalVM = comfyPortalVM
        self.passwordManager = passwordManager
        self.blockedStatsStore = blockedStatsStore
        self.webDownloadManager = webDownloadManager
        self.mcpManager = mcpManager
        self.whatsNewManager = whatsNewManager
        self.defaultsManager = defaultsManager
        self.updateController = updateController
        AppLogging[.startup].log("[AppCoordinator]: Assigned Member Variables")

        if !defaultsManager.seenOnboarding {
            onboardingWindow = windowCoordinator.showWindow(
                id: onboardingID,
                title: "ComfyPortal",
                content: OnboardingView(onFinish: { [weak self] in
                    guard let self else { return }
                    onboardingWindow?.close()
                    defaultsManager.seenOnboarding = true
                    startApp()
                    open(url)
                })
                .environment(defaultsManager)
                .environment(mcpManager)
                .environment(analyticsManager)
                .environment(tabManager.services.searchCoordinator)
            )
        } else {
            startApp()
            open(url)
        }
    }

    init(
        shortcuts : Shortcuts,
        tabManager : TabManager,
        profileManager : ProfileManager,
        faviconService : FaviconService,
        comfyPortalVM : ComfyPortalViewModel,
        passwordManager : PasswordManager,
        blockedStatsStore: BlockStatsStore,
        webDownloadManager: WebDownloadManager,
        mcpManager: MCPManager,
        analyticsManager: AnalyticsManager,
        whatsNewManager: WhatsNewManager,
        updateController: UpdateController,
        defaultsManager: DefaultsManager
    ) {
        self.shortcuts = shortcuts
        self.tabManager = tabManager
        self.profileManager = profileManager
        self.faviconService = faviconService
        self.comfyPortalVM = comfyPortalVM
        self.passwordManager = passwordManager
        self.blockedStatsStore = blockedStatsStore
        self.webDownloadManager = webDownloadManager
        self.updateController = updateController
        self.defaultsManager = defaultsManager
        self.mcpManager = mcpManager
        self.whatsNewManager = whatsNewManager
        AppLogging[.startup].log("[AppCoordinator]: Assigned Member Variables")

        if !defaultsManager.seenOnboarding {
            onboardingWindow = windowCoordinator.showWindow(
                id: onboardingID,
                title: "ComfyPortal",
                content: OnboardingView(onFinish: { [weak self] in
                    guard let self else { return }
                    onboardingWindow?.close()
                    defaultsManager.seenOnboarding = true
                    startApp()
                })
                .environment(defaultsManager)
                .environment(mcpManager)
                .environment(analyticsManager)
                .environment(tabManager.services.searchCoordinator)
            )
        } else {
            startApp()
        }
    }

    private func startApp() {
        openMainApp()
        openWhatsNewIfNeeded()
        assignWebExtensionClosures()
        assignWebExtensionsPerProfile()
        assignMCPClosures()
#if canImport(MCPKit)
        mcpManager.startIfEnabled()
#endif
        registerShortcuts()
        /// this triggers the monitor to start
        let _ = ModifierMonitor.shared
    }

    /// Function Opens a URL
    public func open(_ url: URL) {
        tabManager.loadUrlOnLaunch(url)
        if let mainWindowID, let window = windows[mainWindowID] {
            window.makeKeyAndOrderFront(nil)
        }
    }

    public func saveTabs() {
        tabManager.saveTabs()
    }

    func reopenMainWindow() {
        if let mainWindowID, let window = windows[mainWindowID] {
            window.makeKeyAndOrderFront(nil)
        } else {
            openMainApp()
        }
    }

    /**
     * Grab the screen under the mouse
     */
    private nonisolated static func screenUnderMouse() -> NSScreen? {
        let loc = NSEvent.mouseLocation
        return NSScreen.screens.first {
            NSMouseInRect(loc, $0.frame, false)
        }
    }

#if DEBUG
    public func createTestPasswordPrompt() {
        passwordManager.createTestPasswordPrompt()
    }
#endif

    func closeWindow() {
        for id in Array(windows.keys) {
            self.windowCoordinator.closeWindow(id: id.uuidString)
        }
    }

    private func openMainApp() {
        AppLogging[.startup].log("[AppCoordinator]: Opening Main App Window")
        let (size, targetScreen) = getWindowSize()

        if mainWindowID == nil {
            mainWindowID = UUID()
        }
        let window = createNewWindow(id: mainWindowID!, withSize: size)
        window.makeFirstResponder(window.contentView)
        AppLogging[.startup].log("[AppCoordinator]: Showed Window")

        if let targetScreen {
            let frame = targetScreen.visibleFrame
            window.setFrameOrigin(CGPoint(
                x: frame.midX - window.frame.width / 2,
                y: frame.midY - window.frame.height / 2
            ))
        }
        self.windows[mainWindowID!] = window
    }

    /// Opens another browser window and retains it until it closes.
    func openNewWindow() {
        AppLogging[.startup].log("[AppCoordinator]: Opening App Window")
        let (size, targetScreen) = getWindowSize()

        let id = UUID()
        let window = createNewWindow(id: id, withSize: size)
        window.makeFirstResponder(window.contentView)
        AppLogging[.startup].log("[AppCoordinator]: Showed Window")

        if let targetScreen {
            let frame = targetScreen.visibleFrame
            window.setFrameOrigin(CGPoint(
                x: frame.midX - window.frame.width / 2,
                y: frame.midY - window.frame.height / 2
            ))
        }
        self.windows[id] = window
    }

    private func getWindowSize() -> (NSSize, NSScreen?) {
        let targetScreen = AppCoordinator.screenUnderMouse() ?? NSScreen.main

        let size: NSSize
        if let targetScreen {
            size = .init(width: targetScreen.visibleFrame.width - 100, height: targetScreen.visibleFrame.height - 100)
        } else {
            size = .init(width: 500, height: 500)
        }
        return (size, targetScreen)
    }

    private func createNewWindow(id: UUID, withSize size: NSSize) -> NSWindow {
        let window = windowCoordinator.showWindow(
            id: id.uuidString,
            title: "ComfyPortal",
            content: ComfyPortalRoot(
                tabManager: tabManager,
                comfyPortalVM: comfyPortalVM,
                passwordManager: passwordManager,
                faviconService: faviconService,
                blockStatsStore: blockedStatsStore,
                webDownloadManager: webDownloadManager,
                defaultsManager: defaultsManager,
                updateController: updateController,
                whatsNewManager: whatsNewManager
            ),
            size: size,
            isMiniaturizable: true,
            alwaysActiveFocusedLook: true,
            onClose: { [weak self] in
                guard let self else { return }
                AppLogging[.lifecycle].log("Close Window: \(id.uuidString) Saving Tabs")
                self.saveTabs()
                self.windows.removeValue(forKey: id)
            }
        )
        return window
    }
}

extension AppCoordinator {

    private func openWhatsNewIfNeeded() {
        if whatsNewManager.shouldShowWhatsNew {
            tabManager.addTab(switchTo: true, loadingWhatsNew: true)
        }
    }

    private func assignWebExtensionsPerProfile() {
        WebExtensionHostStore.shared.warm(for: profileManager.browserProfiles)
    }

    private func assignWebExtensionClosures() {
        WebExtensionHostStore.shared.onOpenNewTab = { [weak self] url, isActive in
            guard let self else { return nil }
            return self.tabManager.addTab(
                switchTo: isActive,
                ignoreLastAddedTab: true,
                loadingUrl: url
            )?.id
        }
    }

    private func assignMCPClosures() {
#if canImport(MCPKit)
        mcpManager.registerAction(
            for: Tool[.focusTab].id,
            action: handleFocusTab
        )
        mcpManager.registerAction(
            for: Tool[.typeIntoElement].id,
            action: handleTypeIntoElement
        )
        mcpManager.registerAction(
            for: Tool[.runJavascript].id,
            action: handleRunJavascript
        )
        mcpManager.registerAction(
            for: Tool[.getElementsOnTab].id,
            action: handleGetElementsOnTab
        )
        mcpManager.registerAction(
            for: Tool[.clickElementIdOnTab].id,
            action: handleClickElementIdOnTab
        )
        mcpManager.registerAction(
            for: Tool[.listTabs].id,
            action: handleListTabs
        )
        mcpManager.registerAction(
            for: Tool[.createNewTab].id,
            action: handleCreateNewTab
        )
        mcpManager.registerAction(
            for: Tool[.imageForTab].id,
            action: handleScreenshotForTabID
        )
        mcpManager.registerAction(
            for: Tool[.scrollTab].id,
            action: handleScrollTab
        )
        mcpManager.registerAction(
            for: Tool[.closeTab].id,
            action: handleCloseTab
        )
        mcpManager.registerAction(
            for: Tool[.dropFileIntoElement].id,
            action: handleDropFileIntoElement
        )
        mcpManager.registerAction(
            for: Tool[.beginBackgroundTabWork].id,
            action: handleBeginBackgroundTabWork
        )
        mcpManager.registerAction(
            for: Tool[.endBackgroundTabWork].id,
            action: handleEndBackgroundTabWork
        )
        mcpManager.registerAction(
            for: Tool[.isTypingIntoConsoleEnabled].id,
            action: handleIsTypingIntoConsoleEnabled
        )
        mcpManager.registerAction(
            for: Tool[.getConsoleLogs].id,
            action: handleGetConsoleLogs
        )
        mcpManager.registerAction(
            for: Tool[.typeIntoConsole].id,
            action: handleTypeIntoConsole
        )
        mcpManager.registerAction(
            for: Tool[.isNetworkInspectionEnabled].id,
            action: handleIsNetworkInspectionEnabled
        )
        mcpManager.registerAction(
            for: Tool[.getNetworkRequests].id,
            action: handleGetNetworkRequests
        )
        mcpManager.registerAction(
            for: Tool[.wakeTabFromHibernation].id,
            action: handleWakeTabFromHibernation
        )
#endif
    }

    private func registerShortcuts() {
        AppLogging[.startup].log("[AppCoordinator]: Registering Shortcut")
        shortcuts.register(
            onNewTab: { [weak self] in
                guard let self else { return }
                tabManager.addTab(switchTo: true)
            },
            onCloseTab: { [weak self] in
                guard let self else { return }
                tabManager.closeActiveTab()
            },
            onReload: { [weak self] in
                guard let self else { return }
                tabManager.reloadActiveTab()
            },
            onFindInPage: { [weak self] in
                guard let self else { return }
                tabManager.activateFindOnPage()
            },
            onTabsSwitcher: { [weak self] in
                guard let self else { return }

                if tabManager.tabSwitcher.isTabSwitcherShown {
                    tabManager.tabSwitcher.nextTabSwitcher()
                    return
                }
                guard !tabManager.tabSwitcher.tabsSwitchedTo.isEmpty else { return }

                tabManager.tabSwitcher.isTabSwitcherShown = true
                tabManager.tabSwitcher.nextTabSwitcher(isFirst: true)

                tabManager.tabSwitcher.loadTabSwitchImageIfNeeded(
                    regularTabs: tabManager.tabs,
                    pinnedTabs: tabManager.pinnedTabs,
                    activeRawTab: tabManager.activeRawTab,
                ) {}
            },
            onTabsSwitcherReleased: { [weak self] in
                guard let self, tabManager.tabSwitcher.isTabSwitcherShown else { return }
                tabManager.applyTabSwitch()
                tabManager.tabSwitcher.isTabSwitcherShown = false
            },
            onReverseTabSwitcher: { [weak self] in
                guard let self else { return }
                guard tabManager.tabSwitcher.isTabSwitcherShown else { return }
                tabManager.tabSwitcher.previousTabSwitcher()
            },
            onEscapeTabSwitcher: { [weak self] in
                guard let self else { return }
                if tabManager.tabSwitcher.isTabSwitcherShown {
                    tabManager.tabSwitcher.isTabSwitcherShown = false
                }
            },
            onResetZoom: { [weak self] in
                guard let self else { return }
                tabManager.resetZoom()
            },
            onZoomIn: { [weak self] in
                guard let self else { return }
                tabManager.zoomCurrentTabIn()
            },
            onZoomOut: { [weak self] in
                guard let self else { return }
                tabManager.zoomCurrentTabOut()
            },
            onOpenClosedTab: { [weak self] in
                guard let self else { return }
                tabManager.openLastClosedTab()
            },
            onCycleLeft: { [weak self] in
                guard let self else { return }
                tabManager.cycleTabLeft()
            },
            onCycleRight: { [weak self] in
                guard let self else { return }
                tabManager.cycleTabRight()
            },
            onReportFeedback: { [weak self] in
                guard let self else { return }
                if defaultsManager.enableFeedbackInApp {
                    /// trigger here
                    comfyPortalVM.onTriggeredFeedbackInApp = true
                }
            }
        )
        AppLogging[.startup].log("[AppCoordinator]: Registering Shortcut Done")
    }

}

#if canImport(MCPKit)
extension AppCoordinator {

    // MARK: - FocusTab
    private func handleFocusTab(params: CallTool.Parameters) async -> CallTool.Result {
        if let id = params.arguments?["ID"]?.stringValue {
            let focused = await MainActor.run {
                self.tabManager.focusTab(id)
            }
            return .init(
                content: [.text(text: "Focused: \(focused ? "True" : "False")", annotations: .none, _meta: .none)],
                isError: !focused
            )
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
            let result = try await self.tabManager.typeTextIntoInput(tabID: tabID, mcpId: mcp_id, text: text, clearFirst: clearFirst, pressEnter: pressEnter)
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
            let result = try await tabManager.runJavascript(tabID: tabID, javascript: javascript)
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
            let element = try await self.tabManager.getElementsOnTab(tabID: tabID)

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
    private func handleClickElementIdOnTab(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let tabID = params.arguments?["ID"]?.stringValue,
           let mcp_id = params.arguments?["mcp-id"]?.stringValue {
            let clicked = try await self.tabManager.clickElement(tabID: tabID, id: mcp_id)

            return .init(
                content: [.text(text: "Clicking: \(clicked)", annotations: .none, _meta: .none)],
                isError: !clicked
            )
        } else {
            return paramError(params: "ID, mcp-id")
        }
    }

    // MARK: - List Tabs
    private func handleListTabs(params: CallTool.Parameters) async -> CallTool.Result {
        let tabs = await MainActor.run {
            self.tabManager.getDescription()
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
                self.tabManager.addTab(switchTo: switchTo, ignoreLastAddedTab: true, loadingSearch: search)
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

    // MARK: - Screenshot For Tab
    private func handleScreenshotForTabID(params: CallTool.Parameters) async -> CallTool.Result {
        if let id = params.arguments?["ID"]?.stringValue {
            let image = await self.tabManager.getScreenshotFor(tabID: id)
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

    // MARK: - Scroll Tab
    private func handleScrollTab(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let direction = params.arguments?["direction"]?.stringValue,
           let tabID = params.arguments?["ID"]?.stringValue,
           let amount = params.arguments?["amount"]?.doubleValue
            ?? params.arguments?["amount"]?.intValue.map({ Double($0) }) {
            let result = try await self.tabManager.scrollTab(tabID: tabID, direction: direction, amount: amount)

            return .init(
                content: [.text(text: "Scroll Result: \(result)", annotations: .none, _meta: .none)],
                isError: pageResultFailed(result)
            )
        } else {
            return paramError(params: "ID direction amount")
        }
    }

    // MARK: - Close Tab
    private func handleCloseTab(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let tabID = params.arguments?["tabID"]?.stringValue {
            try tabManager.closeRegularTabMCP(tabID)
            return .init(
                content: [.text(text: "Closed Tab", annotations: .none, _meta: .none)],
                isError: false
            )
        } else {
            return paramError(params: "tabID")
        }
    }

    // MARK: - Drop File Into Element
    private func handleDropFileIntoElement(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let tabID = params.arguments?["ID"]?.stringValue,
           let mcpId = params.arguments?["mcp-id"]?.stringValue,
           let filePath = params.arguments?["filePath"]?.stringValue {
            let dropped = try await tabManager.dropFilePathIntoInput(tabID: tabID, mcpId: mcpId, filePath: filePath)

            return .init(
                content: [.text(text: "Dropped File Result: \(dropped)", annotations: .none, _meta: .none)],
                isError: !dropped
            )
        } else {
            return paramError(params: "ID, mcp-id, filePath")
        }
    }

    // MARK: - Begin Background Tab
    private func handleBeginBackgroundTabWork(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let tabID = params.arguments?["ID"]?.stringValue {
            try tabManager.beginBackgroundTabWork(tabID: tabID)
            return .init(
                content: [.text(text: "Marked Background", annotations: .none, _meta: .none)]
            )
        } else {
            return paramError(params: "ID")
        }
    }

    // MARK: - End Background Tab
    private func handleEndBackgroundTabWork(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let tabID = params.arguments?["ID"]?.stringValue {
            try tabManager.endBackgroundTabWork(tabID: tabID)
            return .init(
                content: [.text(text: "Marked Background", annotations: .none, _meta: .none)]
            )
        } else {
            return paramError(params: "ID")
        }
    }

    // MARK: - Typing Into Console Enabled
    private func handleIsTypingIntoConsoleEnabled(params: CallTool.Parameters) async throws -> CallTool.Result {
        return .init(
            content: [.text(text: "Typing Into Console Enabled: \(Defaults[.allowMCPToReadConsoleAndNetwork])",  annotations: .none, _meta: .none)]
        )
    }

    private func returnErrorForPageInspectionError() -> CallTool.Result {
        return .init(
            content: [.text(text: "Page inspection is off. The user can turn on \"Let Agents Inspect Pages\" in ComfyPortal's MCP settings.", annotations: .none, _meta: .none)],
            isError: true
        )
    }

    // MARK: - Get Console Logs
    private func handleGetConsoleLogs(params: CallTool.Parameters) async throws -> CallTool.Result {

        if !Defaults[.allowMCPToReadConsoleAndNetwork] {
            return returnErrorForPageInspectionError()
        }

        if let tabID = params.arguments?["ID"]?.stringValue {
            let console = try tabManager.getConsoleLogs(tabID: tabID)
            return .init(
                content: [.text(text: "\(console)", annotations: .none, _meta: .none)]
            )
        } else {
            return paramError(params: "ID")
        }
    }

    // MARK: - Type Into Console
    private func handleTypeIntoConsole(params: CallTool.Parameters) async throws -> CallTool.Result {

        if !Defaults[.allowMCPToReadConsoleAndNetwork] {
            return returnErrorForPageInspectionError()
        }

        if let tabID = params.arguments?["ID"]?.stringValue,
           let javascript = params.arguments?["JavaScript"]?.stringValue {
            let result = try await tabManager.typeIntoConsole(tabID: tabID, javascript: javascript)

            if result {
                return .init(
                    content: [.text(text: "Typed Into Console", annotations: .none, _meta: .none)],
                    isError: false
                )
            } else {
                return .init(
                    content: [.text(text: "Failed To Type Into Console", annotations: .none, _meta: .none)],
                    isError: true
                )
            }
        } else {
            return paramError(params: "ID, JavaScript")
        }
    }

    // MARK: - Network Inspection Enabled
    private func handleIsNetworkInspectionEnabled(params: CallTool.Parameters) async throws -> CallTool.Result {
        return .init(
            content: [.text(text: "Network Inspection Enabled: \(Defaults[.allowMCPToReadConsoleAndNetwork])",  annotations: .none, _meta: .none)]
        )
    }

    // MARK: - Get Netwrok Inspections
    private func handleGetNetworkRequests(params: CallTool.Parameters) async throws -> CallTool.Result {

        if !Defaults[.allowMCPToReadConsoleAndNetwork] {
            return returnErrorForPageInspectionError()
        }

        if let tabID = params.arguments?["ID"]?.stringValue {
            let results = try tabManager.getNetworkRequests(tabID: tabID)

            if results.isEmpty {
                return .init(
                    content: [.text(text: "Network Requests Were Empty",  annotations: .none, _meta: .none)]
                )
            }

            let dataEncoded = try JSONEncoder().encode(results)
            guard let str = String(data: dataEncoded, encoding: .utf8) else {
                return .init(
                    content: [.text(text: "Could Not Encode Json",  annotations: .none, _meta: .none)],
                    isError: true
                )
            }
            return .init(
                content: [.text(text: str,  annotations: .none, _meta: .none)]
            )
        } else {
            return paramError(params: "ID")
        }
    }

    // MARK: - Wake Tab From Hibernation
    private func handleWakeTabFromHibernation(params: CallTool.Parameters) async throws -> CallTool.Result {
        if let tabID = params.arguments?["ID"]?.stringValue {
            try tabManager.wakeTabFromHibernation(tabID: tabID)
            return .init(
                content: [.text(text: "Woke Tab From Hibernation",  annotations: .none, _meta: .none)]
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
#endif
