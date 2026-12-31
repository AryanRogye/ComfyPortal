//
//  ComfyPortalCommands.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/23/26.
//

import SwiftUI
import Defaults
import Deinit
import SearchAutoComplete

struct ComfyPortalCommands: Commands {

    let appDelegate: AppDelegate

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            NewIncognitoTabButton(appDelegate: appDelegate)
        }
        CommandGroup(replacing: .appSettings) {
            SettingsButton()
            CheckForUpdatesButton(appDelegate: appDelegate)
        }
        CommandGroup(after: .windowArrangement) {
            Divider()
            ShowLogsButton()
        }
        CommandGroup(after: .toolbar) {
            ToggleSidebarButton(appDelegate: appDelegate)
            ToggleWebInspectorButton(appDelegate: appDelegate)
            ListAllocations()
        }
        CommandMenu("History") {
            ShowAllHistorySection()
            RecentlyVisitedSection(appDelegate: appDelegate)
            RecentlyClosedSection(appDelegate: appDelegate)
        }

        CommandMenu("Privacy") {
            CreateTestPromptButton(appDelegate: appDelegate)
            ViewBlockedRequestsButton()
        }
#if DEBUG
        CommandMenu("Debug") {
            CreateTestTabsButton(appDelegate: appDelegate)
            BadgeCountDebugView(appDelegate: appDelegate)
        }
#endif
        CommandMenu("Network") {
            EnableProxyToggle()
            Divider()
            ProxySettingsButton()
            ProxyInformationText()
        }
    }

    /// File/ Menu Bar Items

    // MARK: - New Incognito Tab
    /// File/
    ///    New Incognito Tab
    private struct NewIncognitoTabButton: View {
        let appDelegate: AppDelegate

        var body: some View {
            Button("New Incognito Tab") {
                appDelegate.tabManager.addTab(isPrivate: true, switchTo: true)
            }
            .keyboardShortcut("t", modifiers: [.command, .shift])
        }
    }

    /// ComfyPortal/ Menu Bar Items

    // MARK: - Settings
    /// ComfyPortal/
    ///      Settings
    private struct SettingsButton: View {
        @Environment(\.openSettings) private var openSettings

        var body: some View {
            Button("Settings…") {
                openSettings()
            }
            .keyboardShortcut(",", modifiers: .command)
        }
    }

    // MARK: - Check For Updates
    /// ComfyPortal/
    ///      Check For Updates
    private struct CheckForUpdatesButton: View {
        let appDelegate: AppDelegate

        var body: some View {
            Button("Check For Updates") {
                appDelegate.updateController.checkForUpdates()
            }
        }
    }

    /// Window/ Menu Bar Items

    // MARK: - Show Logs
    /// Window/
    ///    Show Logs
    private struct ShowLogsButton: View {
        @Environment(\.openWindow) private var openWindow

        @Default(.enableAppLogging)
        private var enableAppLogging

        var body: some View {
            if enableAppLogging {
                Button("Show Logs") {
                    openWindow(id: "app-logs")
                }
            }
        }
    }

    /// View/ Menu Bar Items

    // MARK: - Toggle Sidebar
    /// View/
    ///   Toggle Sidebar
    private struct ToggleSidebarButton: View {
        let appDelegate: AppDelegate

        var body: some View {
            Button("Toggle Sidebar") {
                withAnimation(.snappy(duration: 0.3)) {
                    appDelegate.comfyPortalVM.toggleTabBar()
                }
            }
            .keyboardShortcut("s", modifiers: .command)
        }
    }

    // MARK: - Toggle Web Inspector
    /// View/
    ///   Toggle Web Inspector
    private struct ToggleWebInspectorButton: View {
        let appDelegate: AppDelegate

        var body: some View {
            Button("Toggle Web Inspector") {
                appDelegate.tabManager.toggleWebInspector()
            }
            .keyboardShortcut("i", modifiers: [.command, .option])
        }
    }

    // MARK: - List Allocations
    /// View/
    ///    Allocations
    private struct ListAllocations: View {

        @Bindable var vm = DeinitViewModel.shared

        var body: some View {
            Menu {
                ForEach(vm.allocationNames.sorted(by: { $0.key < $1.key }), id: \.key) { name, allocations in
                    Menu {
                        ForEach(allocations, id: \.id) { allocation in
                            Menu {
                                Button("View Leaks In Terminal") {
                                    let pid = ProcessInfo.processInfo.processIdentifier
                                    let address = String(describing: allocation.objectIdentifier)
                                        .trimmingPrefix("ObjectIdentifier(")
                                        .dropLast()

                                    let command = "leaks -traceTree \(address) \(pid)"
                                    runInDefaultTerminal(command)
                                }
                                .disabled(allocation.status == .normal)
                            } label: {
                                Text("\(name) - \(allocation.status.rawValue)")
                            }
                        }
                    } label: {
                        Text("\(name) - \(allocations.count)")
                    }
                }
            } label: {
                Text("Allocations")
            }
        }

        func runInDefaultTerminal(_ command: String, in directory: String? = nil) {
            print("Running Script: \(command)")
            let cd = directory.map { "cd \"\($0)\"\n" } ?? ""
            let script = "#!/bin/zsh\n\(cd)\(command)\nexec $SHELL\n"

            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("run-\(UUID().uuidString).command")

            try? script.write(to: url, atomically: true, encoding: .utf8)
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)

            NSWorkspace.shared.open(url)
        }
    }

    /// History/ Menu Bar Items

    /// History/
    ///    Show All History
    private struct ShowAllHistorySection: View {
        @Environment(\.openWindow) private var openWindow

        var body: some View {
            Button("Show All History") {
                openWindow(id: "all-history")
            }
            .keyboardShortcut("y", modifiers: .command)
        }
    }

    // MARK: - History
    /// History/
    ///    Recently Visited
    private struct RecentlyVisitedSection: View {
        let appDelegate: AppDelegate

        var body: some View {
            Section("Recently Visited") {
                ForEach(appDelegate.tabManager.services.searchCoordinator.history) { history in
                    HistoryButton(appDelegate: appDelegate, title: history.displayTitle, url: history.url)
                }
            }
        }
    }

    // MARK: - Recently Closed
    /// History/
    ///    Recently Closed
    private struct RecentlyClosedSection: View {
        let appDelegate: AppDelegate

        var body: some View {
            if !appDelegate.tabManager.closedUrls.isEmpty {
                Section("Recently Closed") {
                    ForEach(appDelegate.tabManager.closedUrls.reversed().prefix(15)) { closed in
                        HistoryButton(appDelegate: appDelegate, title: closed.displayTitle, url: closed.url)
                    }
                }
            }
        }
    }

    private struct HistoryButton: View {
        let appDelegate: AppDelegate
        let title: String
        let url: URL

        var body: some View {
            Button {
                appDelegate.tabManager.addTab(switchTo: true, loadingUrl: url)
            } label: {
                if let image = appDelegate.faviconService.favicon(
                    for: url,
                    declaredAt: nil
                ) {
                    Label {
                        Text(title)
                    } icon: {
                        Image(nsImage: image)
                    }
                } else {
                    Text(title)
                }
            }
            .labelStyle(.titleAndIcon)
        }
    }

    /// Privacy/ Menu Bar Items

    // MARK: - Create Test Prompt
    /// Privacy/
    ///    Create Test Prompt
    private struct CreateTestPromptButton: View {
        let appDelegate: AppDelegate

        var body: some View {
#if DEBUG
            Button("Create Test Prompt", systemImage: "key.viewfinder") {
                appDelegate.appCoordinator?.createTestPasswordPrompt()
            }
#endif
        }
    }

    // MARK: - View Blocked Requests
    /// Privacy/
    ///    View Blocked Requests
    private struct ViewBlockedRequestsButton: View {
        @Environment(\.openWindow) private var openWindow

        var body: some View {
            Button("View Blocked Requests") {
                openWindow(id: "blocked-requests")
            }
        }
    }

    /// Network/ Menu Bar Items

    // MARK: - Enable Proxy
    /// Network/
    ///    Enable Proxy
    private struct EnableProxyToggle: View {
        @Default(.enableProxy)
        private var enableProxy

        @Default(.proxyConfig)
        private var proxyConfig

        var body: some View {
            Toggle("Enable Proxy", isOn: $enableProxy)
                .disabled(!enableProxy && proxyConfig?.isValid != true)
                .onChange(of: enableProxy) {
                    WebViewModel.postEnableProxyServer()
                }
        }
    }

    // MARK: - Proxy Settings
    /// Network/
    ///     Proxy Settings
    private struct ProxySettingsButton: View {
        @Environment(\.openSettings) private var openSettings

        var body: some View {
            Button("Proxy Settings…") {
                SettingsRouter.open(.network)
                openSettings()
            }
        }
    }

    // MARK: - Proxy Information
    /// Network/
    ///     Proxy Information
    private struct ProxyInformationText: View {
        @Default(.enableProxy)
        private var enableProxy

        @Default(.proxyConfig)
        private var proxyConfig

        var body: some View {
            if enableProxy {
                if let proxyConfig {
                    Text("SOCKS5: \(proxyConfig.ip):\(proxyConfig.port)")
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
        }
    }

#if DEBUG

    // MARK: - Create Test Tabs
    /// Debug/
    ///    Create Test Tabs
    private struct CreateTestTabsButton: View {
        let appDelegate: AppDelegate

        var body: some View {
            Button("Create Test Tabs") {
                let urls = [
                    "https://www.apple.com",
                    "https://www.google.com",
                    "https://www.github.com",
                    "https://www.reddit.com",
                    "https://www.youtube.com",
                    "https://www.wikipedia.org",
                    "https://www.amazon.com",
                    "https://www.microsoft.com",
                    "https://www.netflix.com",
                    "https://www.spotify.com",
                    "https://www.twitch.tv",
                    "https://www.discord.com",
                    "https://www.stackoverflow.com",
                    "https://www.nytimes.com",
                    "https://www.bbc.com",
                    "https://www.cnn.com",
                    "https://www.nasa.gov",
                    "https://www.mozilla.org",
                    "https://www.cloudflare.com",
                    "https://www.figma.com",
                    "https://www.canva.com",
                    "https://www.linkedin.com",
                    "https://www.instagram.com",
                    "https://www.pinterest.com"
                ]
                Task {
                    for url in urls {
                        appDelegate.tabManager.addTab(switchTo: true, loadingUrl: URL(string: url)!)
                        try? await Task.sleep(for: .seconds(0.5))
                    }
                }
            }
        }
    }

    private struct BadgeCountDebugView: View {
        let appDelegate: AppDelegate

        var body: some View {
            Section("Badges") {
                Button("Add Badge Count") {
                    appDelegate.tabManager.activeTab?.badgeCount += 1
                }
                Button("Minus Badge Count") {
                    guard let tab = appDelegate.tabManager.activeTab,
                          tab.badgeCount > 0 else { return }

                    tab.badgeCount -= 1
                }
                Button("Clear Badge Count") {
                    appDelegate.tabManager.activeTab?.badgeCount = 0
                }
                Button("Page Add 10 Badge Count From Console") {
                    appDelegate.tabManager.activeTab?.webView?.evaluateJavaScript(
                        """
                        navigator.setAppBadge(10)
                        """
                    )
                }
                Button("Page Clear Badge Count From Console") {
                    appDelegate.tabManager.activeTab?.webView?.evaluateJavaScript(
                        """
                        navigator.clearAppBadge()
                        """
                    )
                }
                Button("Page Set Badge Dot") {
                    appDelegate.tabManager.activeTab?.webView?.evaluateJavaScript(
                        "navigator.setAppBadge()"
                    )
                }
            }
        }
    }
#endif
}
