//
//  ComfyPortalCommands.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/23/26.
//

import SwiftUI
import Defaults

struct ComfyPortalCommands: Commands {

    let appDelegate: AppDelegate
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow

    @Default(.enableAppLogging)
    private var enableAppLogging

    @Default(.enableProxy)
    private var enableProxy

    @Default(.proxyConfig)
    private var proxyConfig

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            newIncognitoTab
        }
        CommandGroup(replacing: .appSettings) {
            settings
            checkForUpdates
        }
        CommandGroup(after: .windowArrangement) {
            Divider()
            showLogs
        }
        CommandGroup(after: .toolbar) {
            toggleSidebar
        }
        CommandMenu("History") {
            history
        }

        CommandMenu("Privacy") {
            createTestPrompt
            viewBlockedRequests
        }
#if DEBUG
        CommandMenu("Debug") {
            printElementsOnPage
            createTestTabs
        }
#endif
        CommandMenu("Network") {
            enableProxyView
            Divider()
            proxySettings
            proxyInformation
        }
    }

    /// File/ Menu Bar Items

    // MARK: - New Incognito Tab
    /// File/
    ///    New Incognito Tab
    private var newIncognitoTab: some View {
        Button("New Incognito Tab") {
            appDelegate.tabManager.addTab(isPrivate: true, switchTo: true)
        }
        .keyboardShortcut("t", modifiers: [.command, .shift])
    }

    /// ComfyPortal/ Menu Bar Items

    // MARK: - Settings
    /// ComfyPortal/
    ///      Settings
    private var settings: some View {
        Button("Settings…") {
            openSettings()
        }
        .keyboardShortcut(",", modifiers: .command)
    }

    // MARK: - Check For Updates
    /// ComfyPortal/
    ///      Check For Updates
    private var checkForUpdates: some View {
        Button("Check For Updates") {
            appDelegate.updateController.checkForUpdates()
        }
    }

    /// Window/ Menu Bar Items

    // MARK: - Show Logs
    /// Window/
    ///    Show Logs
    @ViewBuilder
    private var showLogs: some View {
        if enableAppLogging {
            Button("Show Logs") {
                openWindow(id: "app-logs")
            }
        }
    }

    /// View/ Menu Bar Items

    // MARK: - Toggle Sidebar
    /// View/
    ///   Toggle Sidebar
    private var toggleSidebar: some View {
        Button("Toggle Sidebar") {
            withAnimation(.snappy(duration: 0.3)) {
                appDelegate.comfyPortalVM.toggleTabBar()
            }
        }
        .keyboardShortcut("s", modifiers: .command)
    }

    /// History/ Menu Bar Items

    // MARK: - History
    /// History/
    private var history: some View {
        ForEach(appDelegate.tabManager.services.searchCoordinator.history) { history in
            Button {
                appDelegate.tabManager.addTab(switchTo: true, loadingUrl: history.url)
            } label: {
                if let image = appDelegate.faviconService.favicon(
                    for: history.url,
                    declaredAt: nil
                ) {
                    Label {
                        Text(history.displayTitle)
                    } icon: {
                        Image(nsImage: image)
                    }
                } else {
                    Text(history.displayTitle)
                }
            }
            .labelStyle(.titleAndIcon)
        }
    }

    /// Privacy/ Menu Bar Items

    // MARK: - Create Test Prompt
    /// Privacy/
    ///    Create Test Prompt
    @ViewBuilder
    private var createTestPrompt: some View {
#if DEBUG
        Button("Create Test Prompt", systemImage: "key.viewfinder") {
            appDelegate.appCoordinator?.createTestPasswordPrompt()
        }
#endif
    }

    // MARK: - View Blocked Requests
    /// Privacy/
    ///    View Blocked Requests
    private var viewBlockedRequests: some View {
        Button("View Blocked Requests") {
            openWindow(id: "blocked-requests")
        }
    }

    /// Network/ Menu Bar Items

    // MARK: - Enable Proxy
    /// Network/
    ///    Enable Proxy
    private var enableProxyView: some View {
        Toggle("Enable Proxy", isOn: $enableProxy)
            .disabled(!enableProxy && proxyConfig?.isValid != true)
            .onChange(of: enableProxy) {
                WebViewModel.postEnableProxyServer()
            }
    }

    // MARK: - Proxy Settings
    /// Network/
    ///     Proxy Settings
    private var proxySettings: some View {
        Button("Proxy Settings…") {
            SettingsRouter.open(.network)
            openSettings()
        }
    }

    // MARK: - Proxy Information
    /// Network/
    ///     Proxy Information
    @ViewBuilder
    private var proxyInformation: some View {
        if enableProxy {
            if let proxyConfig {
                Text("SOCKS5: \(proxyConfig.ip):\(proxyConfig.port)")
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
    }

#if DEBUG
    /// Debug/ Menu Bar Items

    // MARK: - Print Elements On Page
    /// Debug/
    ///   Print Elements On Page
    private var printElementsOnPage: some View {
        Button("Print Elements On Page") {
            Task {
                do {
                    let elements = try await self.appDelegate.tabManager.getElementsOnFocusedPage()
                    print(elements ?? "No elements returned")
                } catch {
                    print("Could not read page elements: \(error.localizedDescription)")
                }
            }
        }
    }

    // MARK: - Create Test Tabs
    /// Debug/
    ///    Create Test Tabs
    private var createTestTabs: some View {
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
#endif
}
