import AppKit
import Foundation
import Testing
import WebKit
@testable import ComfyPortal

@Suite(.serialized)
@MainActor
struct TabManagerTests {
    /// Starts with a fresh tab list instead of restoring the user's session.
    private func makeManager() -> (TabManager, () -> Void) {
        let previous = getenv("UI_TESTING").map { String(cString: $0) }
        setenv("UI_TESTING", "1", 1)
        return (TabManager(), {
            if let previous { setenv("UI_TESTING", previous, 1) }
            else { unsetenv("UI_TESTING") }
        })
    }

    @Test func `New manager starts with one active regular tab`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }

        let tab = try #require(manager.tabs.first)
        #expect(manager.tabs.count == 1)
        #expect(manager.pinnedTabs.isEmpty)
        #expect(manager.activeTabID == tab.id)
        #expect(manager.activeTab?.id == tab.id)
    }

    @Test func `Console messages need permission and keep only the newest 200`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.activeTab)

        tab.allowMCPToReadConsoleAndNetwork = false
        tab.addConsoleMessage("ignored")
        #expect(tab.consoleMessages.isEmpty)

        tab.allowMCPToReadConsoleAndNetwork = true
        for number in 1...205 { tab.addConsoleMessage("message \(number)") }
        #expect(tab.consoleMessages.count == 200)
        #expect(tab.consoleMessages.first?.hasSuffix("] message 6") == true)
        #expect(tab.consoleMessages.last?.hasSuffix("] message 205") == true)

        tab.clearConsoleMessages()
        #expect(tab.consoleMessages.isEmpty)
    }

    @Test func `Console messages hide common secrets in URLs`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.activeTab)
        tab.allowMCPToReadConsoleAndNetwork = true

        tab.addConsoleMessage("Blocked https://example.com/log?x=1&auth=HASH+abc_123&Token=secret&y=2 by filter")
        #expect(tab.consoleMessages.last?.hasSuffix(
            "] Blocked https://example.com/log?x=1&auth=[hidden]&Token=[hidden]&y=2 by filter"
        ) == true)

        tab.addConsoleMessage("author=me https://example.com/?author=me&monkey=1")
        #expect(tab.consoleMessages.last?.hasSuffix("] author=me https://example.com/?author=me&monkey=1") == true)
    }

    @Test func `Console log from a page reaches the saved messages`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.activeTab)
        let webView = try #require(tab.webView)
        let coordinator = ComfyPortal.WebView.Coordinator(
            onOpenLinkInNewTab: { _, _ in },
            onOpenLinkInSplitView: { _ in },
            onFinishDownload: { _, _ in },
            onOpenUrl: { _ in return nil },
            didJustNavigateTo: { _, _ in },
            didJustShiftClickOver: { _ in },
            returnToOriginalTabFromPictureInPicture: {},
            passwordManager: PasswordManager(),
            webDownloadManager: WebDownloadManager(),
            blockStatsStore: BlockStatsStore(),
            viewModel: tab
        )
        coordinator.attach(to: webView)
        defer {
            webView.navigationDelegate = nil
            webView.uiDelegate = nil
            webView.configuration.userContentController.removeAllScriptMessageHandlers()
        }

        tab.allowMCPToReadConsoleAndNetwork = true
        _ = try await webView.callAsyncJavaScript("console.log('hello from page')", contentWorld: .page)

        for _ in 0..<50 where !tab.consoleMessages.contains(where: { $0.hasSuffix("hello from page") }) {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(tab.consoleMessages.contains { $0.hasSuffix("hello from page") })
    }

    @Test func `Background tab stays inactive until selected`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let original = try #require(manager.activeTab)

        try await Task.sleep(for: .milliseconds(150))
        let background = try #require(manager.addTab(switchTo: false))
        #expect(manager.tabs.count == 2)
        #expect(manager.activeTabID == original.id)
        #expect(background.lastActiveAt != nil)

        let tab = try #require(manager.tabs.first { $0.id == background.id })
        manager.switchTo(tab: tab)
        #expect(manager.activeTabID == background.id)
        #expect(background.lastActiveAt == nil)
        #expect(original.lastActiveAt != nil)
    }

    @Test func `Web content process termination requires a manual retry even with auto retry enabled`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.activeTab)
        let webView = try #require(tab.webView)
        let coordinator = ComfyPortal.WebView.Coordinator(
            onOpenLinkInNewTab: { _, _ in },
            onOpenLinkInSplitView: { _ in },
            onFinishDownload: { _, _ in },
            onOpenUrl: { _ in return nil },
            didJustNavigateTo: { _, _ in },
            didJustShiftClickOver: { _ in },
            returnToOriginalTabFromPictureInPicture: {},
            passwordManager: PasswordManager(),
            webDownloadManager: WebDownloadManager(),
            blockStatsStore: BlockStatsStore(),
            viewModel: tab
        )
        coordinator.attach(to: webView)
        defer {
            webView.navigationDelegate = nil
            webView.uiDelegate = nil
            webView.configuration.userContentController.removeAllScriptMessageHandlers()
        }
        let navigationDelegate = try #require(webView.navigationDelegate)
        #expect(navigationDelegate.responds(to: NSSelectorFromString("_webView:webContentProcessDidTerminateWithReason:")))

        let url = try #require(URL(string: "data:text/html,%3Ctitle%3ECrash%20Recovery%3C/title%3E"))
        tab.loadURL(url)
        let initialLoad = ContinuousClock.now + .seconds(10)
        while tab.pid == nil && ContinuousClock.now < initialLoad {
            try await Task.sleep(for: .milliseconds(50))
        }
        let originalPID = try #require(tab.pid)
        #expect(webView.title == "Crash Recovery")

        tab.autoRetryEnabled = true
        tab.retryDelay = 0
        coordinator.webView(webView, didFailProvisionalNavigation: nil, withError: URLError(.networkConnectionLost))
        coordinator._webView(webView, webContentProcessDidTerminateWith: .crash)
        coordinator.webView(webView, didFail: nil, withError: URLError(.networkConnectionLost))

        try await Task.sleep(for: .milliseconds(100))
        #expect(tab.showError)
        #expect(tab.errorMessage.contains("page crashed"))
        #expect(tab.pid == nil)

        tab.reload(source: .retryButton)
        let retry = ContinuousClock.now + .seconds(10)
        while tab.pid == nil && ContinuousClock.now < retry {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(tab.pid == originalPID)
        #expect(!tab.showError)
    }

    @Test func `Background tab snapshots render before the tab is selected`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let original = try #require(manager.activeTab)
        let viewport = CGSize(width: 640, height: 480)
        original.webView?.setFrameSize(viewport)

        let background = try #require(manager.addTab(switchTo: false, ignoreLastAddedTab: true))
        let webView = try #require(background.webView)
        webView.loadHTMLString(
            """
            <title>Snapshot Test</title>
            <div style="position: fixed; inset: 0; background: red"></div>
            """,
            baseURL: nil
        )
        let deadline = ContinuousClock.now + .seconds(10)
        while (webView.title != "Snapshot Test" || webView.isLoading), ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        try #require(webView.title == "Snapshot Test" && !webView.isLoading)

        let image = try #require(await manager.getScreenshotFor(tabID: background.id.uuidString))
        #expect(image.size == viewport)
        let cgImage = try #require(image.cgImage(forProposedRect: nil, context: nil, hints: nil))
        let bitmap = NSBitmapImageRep(cgImage: cgImage)
        let color = try #require(bitmap.colorAt(x: bitmap.pixelsWide / 2, y: bitmap.pixelsHigh / 2)?.usingColorSpace(.sRGB))
        #expect(color.redComponent > 0.9 && color.greenComponent < 0.25 && color.blueComponent < 0.25, "\(color)")
        #expect(manager.activeTabID == original.id)
        #expect(webView.window == nil)
    }

    @Test func `Closing active tab selects adjacent tab`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let original = try #require(manager.activeTab)

        try await Task.sleep(for: .milliseconds(150))
        let second = try #require(manager.addTab())
        #expect(manager.activeTabID == second.id)

        manager.closeActiveTab()
        #expect(manager.tabs.map(\.id) == [original.id])
        #expect(manager.activeTabID == original.id)
    }

    @Test func `Pinning and unpinning preserve the tab identity`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.tabs.first)
        let url = try #require(URL(string: "https://example.com"))
        /// pinned tabs need a url, a new tab page has none
        tab.webViewModel.loadURL(url)
        manager.loadUrlOnLaunch(url)

        manager.pinTab(tab)
        #expect(manager.tabs.count == 1)
        let pinned = try #require(manager.pinnedTabs.first)
        #expect(pinned.id == tab.id)

        manager.unPinTab(pinned)
        #expect(manager.pinnedTabs.isEmpty)
        #expect(manager.tabs.contains { $0.id == tab.id })
    }

    @Test func `Pinning the only regular tab leaves one regular tab`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let onlyTab = try #require(manager.tabs.first)
        /// pinned tabs need a url, a new tab page has none
        onlyTab.webViewModel.loadURL(try #require(URL(string: "https://example.com")))

        manager.pinTab(onlyTab, ignoreLastAddedTab: true)

        #expect(manager.tabs.count == 1)
        #expect(manager.pinnedTabs.map(\.id) == [onlyTab.id])
        #expect(manager.tabs.first?.id != onlyTab.id)
        #expect(manager.activeTabID == manager.pinnedTabs.first?.id)
    }

    @Test func `Adding tabs too quickly does not create duplicates`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let originalID = try #require(manager.activeTabID)

        #expect(manager.addTab() == nil)
        #expect(manager.tabs.count == 1)
        #expect(manager.activeTabID == originalID)
    }

    @Test func `Unknown tabs do not change selection or tab count`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let originalID = try #require(manager.activeTabID)
        let foreign = RegularTab(vm: WebViewModel(isPrivate: false, services: manager.services, profile: manager.profile))

        manager.switchTo(tab: foreign)
        manager.closeTab(tab: foreign)
        manager.pinTab(foreign)
        manager.unPinTab(foreign)

        #expect(manager.activeTabID == originalID)
        #expect(manager.tabs.map(\.id) == [originalID])
        #expect(manager.pinnedTabs.isEmpty)
    }

    @Test func `Closing an inactive tab keeps the active tab selected`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let original = try #require(manager.tabs.first)

        try await Task.sleep(for: .milliseconds(150))
        let active = try #require(manager.addTab())
        manager.closeTab(tab: original)

        #expect(manager.tabs.map(\.id) == [active.id])
        #expect(manager.activeTabID == active.id)
    }

    @Test func `Cycling regular tabs wraps at both ends`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let first = try #require(manager.activeTabID)

        try await Task.sleep(for: .milliseconds(150))
        let second = try #require(manager.addTab())
        manager.cycleTabRight()
        #expect(manager.activeTabID == first)
        manager.cycleTabLeft()
        #expect(manager.activeTabID == second.id)
    }

    @Test func `Closing a hibernated tab still records its URL in closed tabs`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }

        try await Task.sleep(for: .milliseconds(150))
        let url = try #require(URL(string: "https://example.com"))
        let background = try #require(manager.addTab(switchTo: false, loadingUrl: url))

        /// Same state as a tab restored at launch and never opened: no `webView`
        background.hibernate()
        background.loadFaviconWithoutOpening()
        #expect(background.webView == nil)

        let tab = try #require(manager.tabs.first { $0.id == background.id })
        manager.closeTab(tab: tab)

        #expect(manager.closedUrls.last?.url == url)
    }

    @Test func `Closing a pinned tab hibernates it and selects a regular tab`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let original = try #require(manager.tabs.first)
        let url = try #require(URL(string: "https://example.com"))
        /// pinned tabs need a url, a new tab page has none
        original.webViewModel.loadURL(url)
        manager.pinTab(original)
        let pinned = try #require(manager.pinnedTabs.first)

        manager.loadUrlOnLaunch(url)
        let regularID = try #require(manager.activeTabID)
        manager.switchTo(tab: pinned)
        manager.closeActiveTab()

        #expect(manager.pinnedTabs.map(\.id) == [pinned.id])
        #expect(manager.pinnedTabs.first { $0.id == pinned.id }?.isHibernated == true)
        #expect(manager.activeTabID == regularID)
    }

    @Test(arguments: [true, false])
    func `Duplicating a split tab preserves source focus and starts both new panes unfocused`(leftFocused: Bool) throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }

        let googleURL = try #require(URL(string: "https://google.com"))
        let youtubeURL = try #require(URL(string: "https://www.youtube.com"))
        let googleTab = try addRegularTabWithCurrentURL(googleURL, to: manager)
        let youtubeTab = try addRegularTabWithCurrentURL(youtubeURL, to: manager)
        manager.switchTo(tab: googleTab)
        googleTab.webViewModel.isWebViewFocused = true
        manager.splitTab(youtubeTab)

        let source = try #require(manager.tabs.first { $0.id == googleTab.id })
        let split = try #require(source.split?.webViewModel)
        #expect(source.webViewModel.isWebViewFocused)
        #expect(!split.isWebViewFocused)
        #expect(split.requestedURL == youtubeURL)
        split.loadFaviconWithoutOpening(youtubeURL)
        source.webViewModel.isWebViewFocused = leftFocused
        split.isWebViewFocused = !leftFocused

        manager.duplicateTab(source)

        let copy = try #require(manager.tabs.first { $0.id == manager.activeTabID })
        let copiedSplit = try #require(copy.split?.webViewModel)
        #expect(copy.id != source.id)
        #expect(copy.webViewModel.requestedURL == googleURL)
        #expect(copiedSplit.requestedURL == youtubeURL)
        #expect(source.webViewModel.isWebViewFocused == leftFocused)
        #expect(split.isWebViewFocused == !leftFocused)
        #expect(!copy.webViewModel.isWebViewFocused)
        #expect(!copiedSplit.isWebViewFocused)
    }

    @Test func `Splitting a tab creates a distinct pane and splitting again preserves it`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.tabs.first)
        let primary = tab.webViewModel

        manager.splitTab(tab)

        for tab in manager.tabs {
            print("Tab: \(tab.webViewModel.pageTitle)")
            print("Split: \(tab.split != nil)")
        }

        try? await Task.sleep(for: .seconds(1))
        let split = try #require(manager.tabs.first { $0.id == tab.id }?.split?.webViewModel)
        #expect(split !== primary)
        #expect(split.isPrivate == primary.isPrivate)
        #expect(manager.tabs.count == 1)
        #expect(manager.activeTabID == tab.id)

        let updatedTab = try #require(manager.tabs.first { $0.id == tab.id })
        manager.splitTab(updatedTab)
        #expect(manager.tabs.first { $0.id == tab.id }?.split?.webViewModel === split)
    }

    @Test func `Closing the split pane preserves the primary pane`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.tabs.first)
        let primary = tab.webViewModel
        manager.splitTab(tab)
        let split = try #require(manager.tabs.first { $0.id == tab.id }?.split?.webViewModel)

        manager.closePane(split, in: tab.id)

        let remaining = try #require(manager.tabs.first)
        #expect(remaining.split == nil)
        #expect(remaining.webViewModel === primary)
        #expect(manager.activeTab === primary)
        #expect(manager.tabs.count == 1)
    }

    @Test func `Closing the primary pane promotes the split pane`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.tabs.first)
        let primary = tab.webViewModel
        let originalID = tab.id
        manager.splitTab(tab)
        let split = try #require(manager.tabs.first { $0.id == tab.id }?.split?.webViewModel)

        manager.closePane(primary, in: originalID)

        let remaining = try #require(manager.tabs.first)
        #expect(remaining.split == nil)
        #expect(remaining.webViewModel === split)
        #expect(manager.activeTab === split)
        #expect(manager.activeTabID == remaining.id)
        #expect(manager.tabs.count == 1)
    }

    @Test func `Closing an unrelated pane or using an unknown tab ID leaves the split intact`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.tabs.first)
        let primary = tab.webViewModel
        manager.splitTab(tab)
        let split = try #require(manager.tabs.first { $0.id == tab.id }?.split?.webViewModel)
        let foreign = WebViewModel(isPrivate: false, services: manager.services, profile: manager.profile)

        manager.closePane(foreign, in: tab.id)
        manager.closePane(split, in: UUID())

        let remaining = try #require(manager.tabs.first)
        #expect(remaining.webViewModel === primary)
        #expect(remaining.split?.webViewModel === split)
        #expect(manager.activeTab === primary)
    }

    @Test func `Command W closes one pane of the only split tab`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.tabs.first)
        let primary = tab.webViewModel
        manager.splitTab(tab)
        let split = try #require(manager.tabs.first { $0.id == tab.id }?.split?.webViewModel)

        manager.closeActiveTab()

        let remaining = try #require(manager.tabs.first)
        #expect(manager.tabs.count == 1)
        #expect(remaining.split == nil)
        #expect(remaining.webViewModel === primary || remaining.webViewModel === split)
        #expect(manager.activeTab === remaining.webViewModel)
    }

    @Test func `Closing a split tab closes one pane and keeps the tab selected`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let other = try #require(manager.tabs.first)
        try await Task.sleep(for: .milliseconds(150))
        let active = try #require(manager.addTab())
        let tab = try #require(manager.tabs.first { $0.id == active.id })
        let primary = tab.webViewModel
        manager.splitTab(tab)
        let split = try #require(manager.tabs.first { $0.id == tab.id }?.split?.webViewModel)

        manager.closeTab(tab: tab)

        #expect(manager.tabs.count == 2)
        #expect(manager.tabs.contains { $0.id == other.id })
        let remaining = try #require(manager.tabs.first { $0.webViewModel === primary || $0.webViewModel === split })
        #expect(remaining.split == nil)
        #expect(manager.activeTab === remaining.webViewModel)
    }

    // MARK: - Split Matrix
    //
    // The active tab decides where the split lives, the tab the split was called
    // on decides what the secondary pane loads.
    //
    // | Active  | Selected       | Host               | Secondary pane |
    // |---------|----------------|--------------------|----------------|
    // | Regular | Itself         | Active regular tab | Home           |
    // | Regular | Another regular| Active regular tab | Selected URL   |
    // | Regular | Pinned         | Active regular tab | Selected URL   |
    // | Pinned  | Itself         | New regular tab    | Home           |
    // | Pinned  | Regular        | New regular tab    | Selected URL   |
    // | Pinned  | Another pinned | New regular tab    | Selected URL   |
    //
    // These tests stay synchronous on purpose. `currentURL` is set directly with
    // `loadFaviconWithoutOpening`, and awaiting would let WebKit's URL observer
    // overwrite it before `splitTab` runs.

    /// Adds a background regular tab with `currentURL` already set to `url`.
    private func addRegularTabWithCurrentURL(_ url: URL, to manager: TabManager) throws -> RegularTab {
        let vm = try #require(manager.addTab(switchTo: false, ignoreLastAddedTab: true, loadingUrl: url))
        vm.loadFaviconWithoutOpening(url)
        return try #require(manager.tabs.first { $0.id == vm.id })
    }

    /// Pins a new tab for `url` and returns it with `currentURL` already set.
    private func addPinnedTabWithCurrentURL(_ url: URL, to manager: TabManager) throws -> PinnedTab {
        let regular = try addRegularTabWithCurrentURL(url, to: manager)
        try #require(manager.pinTab(regular, ignoreLastAddedTab: true))
        return try #require(manager.pinnedTabs.first { $0.id == regular.id })
    }

    @Test func `Active regular tab split on itself loads home in the secondary pane`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.tabs.first)

        manager.splitTab(tab)

        let host = try #require(manager.tabs.first { $0.id == tab.id })
        let split = try #require(host.split?.webViewModel)
        #expect(split.requestedURL == split.searchEngine.homeURL)
        #expect(manager.activeTabID == tab.id)
        #expect(manager.tabs.count == 1)
    }

    @Test func `Active regular tab split on another regular tab loads that tab's URL`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let active = try #require(manager.tabs.first)
        let url = try #require(URL(string: "https://example.com/other"))
        let other = try addRegularTabWithCurrentURL(url, to: manager)

        manager.splitTab(other)
        try await Task.sleep(for: .milliseconds(500))

        let host = try #require(manager.tabs.first { $0.id == active.id })
        let split = try #require(host.split?.webViewModel)
        #expect(split.requestedURL == url)
        #expect(split !== other.webViewModel)
        #expect(manager.activeTabID == active.id)

        /// the selected tab is left alone
        let untouched = try #require(manager.tabs.first { $0.id == other.id })
        #expect(untouched.split == nil)
        #expect(untouched.webViewModel === other.webViewModel)
        #expect(manager.tabs.count == 2)
    }

    @Test func `Active regular tab split on a pinned tab loads the pinned tab's URL`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let active = try #require(manager.tabs.first)
        let url = try #require(URL(string: "https://example.com/pinned"))
        let pinned = try addPinnedTabWithCurrentURL(url, to: manager)
        #expect(manager.activeTabID == active.id)

        manager.splitTab(pinned)
        try await Task.sleep(for: .milliseconds(150))

        let host = try #require(manager.tabs.first { $0.id == active.id })
        let split = try #require(host.split?.webViewModel)
        #expect(split.requestedURL == url)
        #expect(split !== pinned.webViewModel)
        #expect(manager.activeTabID == active.id)
        #expect(manager.pinnedTabs.map(\.id) == [pinned.id])
        #expect(manager.pinnedTabs.first?.webViewModel === pinned.webViewModel)
    }

    @Test func `Active pinned tab split on itself opens a new regular tab with a home split`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let url = try #require(URL(string: "https://example.com/pinned"))
        let pinned = try addPinnedTabWithCurrentURL(url, to: manager)
        manager.switchTo(tab: pinned)
        let regularIDsBefore = Set(manager.tabs.map(\.id))

        manager.splitTab(pinned)

        let host = try #require(manager.tabs.first { !regularIDsBefore.contains($0.id) })
        #expect(manager.tabs.count == regularIDsBefore.count + 1)
        #expect(manager.activeTabID == host.id)
        #expect(host.webViewModel.requestedURL == url)
        #expect(host.webViewModel !== pinned.webViewModel)

        let split = try #require(host.split?.webViewModel)
        #expect(split.requestedURL == split.searchEngine.homeURL)

        /// the pinned tab stays pinned with the same web view
        #expect(manager.pinnedTabs.map(\.id) == [pinned.id])
        #expect(manager.pinnedTabs.first?.webViewModel === pinned.webViewModel)
    }

    @Test func `Active pinned tab split on a regular tab opens a new regular tab with that tab's URL`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let pinnedURL = try #require(URL(string: "https://example.com/pinned"))
        let regularURL = try #require(URL(string: "https://example.com/regular"))
        let pinned = try addPinnedTabWithCurrentURL(pinnedURL, to: manager)
        let regular = try addRegularTabWithCurrentURL(regularURL, to: manager)
        manager.switchTo(tab: pinned)
        let regularIDsBefore = Set(manager.tabs.map(\.id))

        manager.splitTab(regular)
        try await Task.sleep(for: .milliseconds(150))

        let host = try #require(manager.tabs.first { !regularIDsBefore.contains($0.id) })
        #expect(manager.activeTabID == host.id)
        #expect(host.webViewModel.requestedURL == pinnedURL)

        let split = try #require(host.split?.webViewModel)
        #expect(split.requestedURL == regularURL)
        #expect(split !== regular.webViewModel)

        let untouched = try #require(manager.tabs.first { $0.id == regular.id })
        #expect(untouched.split == nil)
        #expect(untouched.webViewModel === regular.webViewModel)
        #expect(manager.pinnedTabs.first?.webViewModel === pinned.webViewModel)
    }

    @Test func `Active pinned tab split on another pinned tab opens a new regular tab with that tab's URL`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let activeURL = try #require(URL(string: "https://example.com/active"))
        let otherURL = try #require(URL(string: "https://example.com/other"))
        let activePinned = try addPinnedTabWithCurrentURL(activeURL, to: manager)
        let otherPinned = try addPinnedTabWithCurrentURL(otherURL, to: manager)
        manager.switchTo(tab: activePinned)
        let regularIDsBefore = Set(manager.tabs.map(\.id))

        manager.splitTab(otherPinned)
        try await Task.sleep(for: .milliseconds(150))

        let host = try #require(manager.tabs.first { !regularIDsBefore.contains($0.id) })
        #expect(manager.activeTabID == host.id)
        #expect(host.webViewModel.requestedURL == activeURL)

        let split = try #require(host.split?.webViewModel)
        #expect(split.requestedURL == otherURL)
        #expect(split !== otherPinned.webViewModel)

        #expect(manager.pinnedTabs.map(\.id) == [activePinned.id, otherPinned.id])
        #expect(manager.pinnedTabs.first { $0.id == activePinned.id }?.webViewModel === activePinned.webViewModel)
        #expect(manager.pinnedTabs.first { $0.id == otherPinned.id }?.webViewModel === otherPinned.webViewModel)
    }

    // MARK: - Split Edge Cases

    @Test("Public splits do not load private tab URLs", arguments: [false, true])
    func publicSplitsDoNotLoadPrivateTabURLs(usePinnedHost: Bool) throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }

        if usePinnedHost {
            let pinnedURL = try #require(URL(string: "https://example.com/pinned"))
            let pinned = try addPinnedTabWithCurrentURL(pinnedURL, to: manager)
            manager.switchTo(tab: pinned)
        }
        let host = try #require(manager.activeRawTab)
        try #require(!host.isPrivate)

        let privateURL = try #require(URL(string: "https://example.com/private"))
        let privateVM = try #require(manager.addTab(
            isPrivate: true,
            switchTo: false,
            ignoreLastAddedTab: true
        ))
        privateVM.loadFaviconWithoutOpening(privateURL)
        let privateTab = try #require(manager.tabs.first { $0.id == privateVM.id })
        try #require(privateTab.isPrivate && privateVM.currentURL == privateURL)
        manager.splitTab(privateTab)

        let publicSplitURLs = manager.tabs.compactMap { tab -> URL? in
            guard let split = tab.split?.webViewModel, !split.isPrivate else { return nil }
            return split.requestedURL
        }
        #expect(!publicSplitURLs.contains(privateURL))
    }

    @Test func `Split on a tab without a current URL falls back to home`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let active = try #require(manager.tabs.first)
        /// a fresh tab shows the new tab page, so it has no `currentURL`
        let blankVM = try #require(manager.addTab(switchTo: false, ignoreLastAddedTab: true))
        let blank = try #require(manager.tabs.first { $0.id == blankVM.id })
        #expect(blank.webViewModel.currentURL == nil)

        manager.splitTab(blank)
        try await Task.sleep(for: .milliseconds(150))

        let split = try #require(manager.tabs.first { $0.id == active.id }?.split?.webViewModel)
        #expect(split.requestedURL == split.searchEngine.homeURL)
    }

    @Test func `Split on another tab is ignored when the active regular tab is already split`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let active = try #require(manager.tabs.first)
        manager.splitTab(active)
        let existingSplit = try #require(manager.tabs.first { $0.id == active.id }?.split?.webViewModel)
        let url = try #require(URL(string: "https://example.com/other"))
        let other = try addRegularTabWithCurrentURL(url, to: manager)

        manager.splitTab(other)

        #expect(manager.tabs.first { $0.id == active.id }?.split?.webViewModel === existingSplit)
        #expect(manager.tabs.first { $0.id == other.id }?.split == nil)
        #expect(manager.tabs.count == 2)
    }

    @Test func `Split is ignored when the active pinned tab has no current URL`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let url = try #require(URL(string: "https://example.com/pinned"))
        /// pin without setting `currentURL`, the page never finished loading
        let vm = try #require(manager.addTab(switchTo: false, ignoreLastAddedTab: true, loadingUrl: url))
        let regular = try #require(manager.tabs.first { $0.id == vm.id })
        try #require(manager.pinTab(regular, ignoreLastAddedTab: true))
        let pinned = try #require(manager.pinnedTabs.first { $0.id == regular.id })
        manager.switchTo(tab: pinned)
        try #require(pinned.webViewModel.currentURL == nil)
        let regularIDsBefore = manager.tabs.map(\.id)

        manager.splitTab(pinned)

        #expect(manager.tabs.map(\.id) == regularIDsBefore)
        #expect(manager.tabs.allSatisfy { $0.split == nil })
        #expect(manager.activeTabID == pinned.id)
    }

    @Test func `Splitting from a pinned tab is not blocked by a tab added moments before`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let url = try #require(URL(string: "https://example.com/pinned"))
        let pinned = try addPinnedTabWithCurrentURL(url, to: manager)
        manager.switchTo(tab: pinned)
        /// `makeManager` just added the launch tab, so a throttled `addTab` would return nil here
        #expect(manager.addTab() == nil)
        let regularIDsBefore = Set(manager.tabs.map(\.id))

        manager.splitTab(pinned)

        let host = try #require(manager.tabs.first { !regularIDsBefore.contains($0.id) })
        #expect(host.split != nil)
        #expect(manager.activeTabID == host.id)
    }

    @Test func `New tab shows the new tab page instead of loading the search engine home`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }

        try await Task.sleep(for: .milliseconds(150))
        let newTab = try #require(manager.addTab())

        #expect(newTab.isShowingNewTabPage)
        #expect(newTab.requestedURL == nil)
        #expect(newTab.pageTitle == "New Tab")
        #expect(newTab.isSearchFocused == false)
    }

    @Test func `Opening a tab with a URL skips the new tab page`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }

        try await Task.sleep(for: .milliseconds(150))
        let url = try #require(URL(string: "https://example.com"))
        let tab = try #require(manager.addTab(loadingUrl: url))

        #expect(tab.isShowingNewTabPage == false)
        #expect(tab.requestedURL == url)
    }

    @Test func `Searching from the new tab page leaves it`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.activeTab)
        #expect(tab.isShowingNewTabPage)

        tab.loadURL("https://example.com")

        #expect(tab.isShowingNewTabPage == false)
        #expect(tab.requestedURL?.host == "example.com")
    }

    @Test func `Waking a hibernated new tab page keeps the new tab page`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.activeTab)

        tab.hibernate()
        tab.wake()

        #expect(tab.isShowingNewTabPage)
        #expect(tab.requestedURL == nil)
    }

}
