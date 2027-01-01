import Deinit
import Foundation
import Testing
import WebKit
@testable import ComfyPortal

/// Checks that pages we throw away really leave memory.
@Suite(.serialized)
@MainActor
struct TabDeallocationTests {
    /// Starts with a fresh tab list instead of restoring the user's session.
    private func makeManager() -> (TabManager, () -> Void) {
        let previous = getenv("UI_TESTING").map { String(cString: $0) }
        setenv("UI_TESTING", "1", 1)
        return (TabManager(), {
            if let previous { setenv("UI_TESTING", previous, 1) }
            else { unsetenv("UI_TESTING") }
        })
    }

    /// Makes a page the way the peek overlay does.
    /// The coordinator matters: the web view holds on to it, and it holds on to the
    /// page. That loop keeps both alive until `cleanUpWebView` breaks it.
    private func makePeek(services: WebViewModelServices) throws -> WebViewModel {
        let peek = WebViewModel(
            services: services,
            profile: .init(id: UUID(), name: "Default", isDefault: true)
        )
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
            viewModel: peek
        )
        coordinator.attach(to: try #require(peek.webView))
        return peek
    }

    /// Checks every 50ms until `condition` is true, and gives up after 5 seconds.
    /// WebKit can take a moment to let go of a web view.
    private func waitUntil(_ condition: () -> Bool) async throws -> Bool {
        for _ in 0..<100 {
            if condition() { return true }
            try await Task.sleep(for: .milliseconds(50))
        }
        return condition()
    }

    /// Proves the setup above can be freed, so a failure in the next test is a real leak.
    @Test func `Closing a peek frees its page`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }

        var peek: WebViewModel? = try makePeek(services: manager.services)
        weak let page = peek
        weak let webView = peek?.webView

        manager.cleanUpWebView(try #require(peek))
        peek = nil

        #expect(try await waitUntil { page == nil && webView == nil })
    }

    /// A tab only has room for one split. If the tab is already split, `splitTab` says
    /// no by returning false, and the peek cleans up its page since nobody kept it.
    @Test func `Peeked page is freed when the tab is already split`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        manager.splitTab(try #require(manager.tabs.first))
        let existingSplit = try #require(manager.tabs.first?.split?.webViewModel)

        var peek: WebViewModel? = try makePeek(services: manager.services)
        weak let page = peek
        weak let webView = peek?.webView

        /// Same steps as `PeekOverlay.splitTab()`
        let didSplit = manager.splitTab(try #require(peek))
        #expect(didSplit == false)
        if !didSplit { manager.cleanUpWebView(try #require(peek)) }
        peek = nil

        #expect(manager.tabs.first?.split?.webViewModel === existingSplit)
        #expect(try await waitUntil { page == nil && webView == nil })
    }

    /// Holds on to a closed tab on purpose, so the registry should warn about it.
    /// If it stays quiet, a real leak of a hibernated tab would go unnoticed.
    @Test func `Closing a hibernated tab tells the registry to watch it`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        /// Warn right away instead of after the usual 5 seconds.
        DeinitRegistry.setWarningDelay(0.05)
        defer {
            DeinitRegistry.setWarningDelay(5)
            manager.tabExpiration.stop()
            restoreEnvironment()
        }

        let page = try #require(manager.addTab(switchTo: false, ignoreLastAddedTab: true))
        page.hibernate()
        manager.closeTab(tab: try #require(manager.tabs.first { $0.id == page.id }))

        #expect(try await waitUntil { DeinitRegistry.status(for: page) == .warning })
    }
}
