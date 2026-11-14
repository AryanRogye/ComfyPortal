import Foundation
import Testing
@testable import ComfyPortal

@Suite(.serialized)
@MainActor
struct SplitTabTests {
    @Test func `Split opens home and routes commands to focused pane`() async throws {
        let previous = getenv("UI_TESTING").map { String(cString: $0) }
        setenv("UI_TESTING", "1", 1)
        defer {
            if let previous { setenv("UI_TESTING", previous, 1) }
            else { unsetenv("UI_TESTING") }
        }
        let manager = TabManager()
        defer { manager.tabExpiration.stop() }
        let tab = try #require(manager.tabs.first)
        let primary = tab.webViewModel
        #expect(tab.id == primary.id)

        manager.splitTab(tab)
        let split = try #require(manager.tabs.first(where: { $0.id == tab.id })?.split)
        #expect(split.webViewModel !== primary)
        #expect(manager.activeTab === primary)
        #expect(manager.tabs.count == 1)
        #expect(split.webViewModel.currentURL != nil || split.webViewModel.requestedURL != nil)

        #expect(manager.activeCommandTarget === primary)
        split.webViewModel.isSearchFocused = true
        #expect(manager.activeCommandTarget === split.webViewModel)
        split.webViewModel.isSearchFocused = false
        #expect(manager.activeCommandTarget === primary)
        manager.pinTab(tab)
        #expect(manager.pinnedTabs.isEmpty)

        try await Task.sleep(for: .milliseconds(150))
        let other = try #require(manager.addTab(switchTo: true))
        #expect(manager.activeTab === other)
        manager.switchTo(tab: tab)
        #expect(manager.activeTabID == tab.id)
        #expect(manager.activeTab === primary)
        manager.closeTab(tab: tab)
        #expect(manager.tabs.first(where: { $0.id == tab.id })?.split == nil)
        #expect(manager.tabs.count == 1)
    }

    @Test func `Closing either pane preserves tab identity and surviving page`() throws {
        let previous = getenv("UI_TESTING").map { String(cString: $0) }
        setenv("UI_TESTING", "1", 1)
        defer {
            if let previous { setenv("UI_TESTING", previous, 1) }
            else { unsetenv("UI_TESTING") }
        }
        let manager = TabManager()
        defer { manager.tabExpiration.stop() }
        let tab = try #require(manager.tabs.first)
        manager.splitTab(tab)
        let right = try #require(manager.tabs.first(where: { $0.id == tab.id })?.split?.webViewModel)
        manager.closePane(tab.webViewModel, in: tab.id)
        #expect(manager.tabs.first?.split == nil)
        #expect(manager.tabs.first?.id == right.id)
        #expect(manager.activeTabID == right.id)
        #expect(manager.activeTab === right)

        let current = try #require(manager.tabs.first)
        manager.splitTab(current)
        let secondRight = try #require(manager.tabs.first?.split?.webViewModel)
        manager.closePane(secondRight, in: current.id)
        #expect(manager.tabs.first?.id == right.id)
        #expect(manager.activeTab === right)
    }
    @Test func `Restoration keeps only the original page of a split`() throws {
        let defaults = UserDefaults.standard
        let keys = ["savedTabs", "pinnedTabs", "activeTabID"]
        let previous = Dictionary(uniqueKeysWithValues: keys.map { ($0, defaults.object(forKey: $0)) })
        defer {
            for key in keys {
                if let value = previous[key] ?? nil { defaults.set(value, forKey: key) }
                else { defaults.removeObject(forKey: key) }
            }
        }
        let services = WebViewModelServices(
            networkFilteringService: NetworkFilteringService(),
            popupFilteringService: PopupFilteringService(),
            searchCoordinator: SearchCoordinator()
        )
        let primary = WebViewModel(services: services)
        primary.loadURL("https://example.com/original")
        var tab = RegularTab(vm: primary)
        let secondary = WebViewModel(services: services)
        secondary.loadHome()
        tab.split = SplitTabState(webViewModel: secondary)
        #expect(tab.split?.webViewModel !== primary)
        let restoration = TabRestoration()
        restoration.saveTabs(tabs: [tab], pinnedTabs: [], activeTabID: tab.id)
        let restored = try #require(restoration.restoreRegularTabs(services: services))
        #expect(restored.count == 1)
        #expect(restored.first?.id == tab.id)
        #expect(restored.first?.webViewModel.requestedURL?.host == primary.requestedURL?.host)
        #expect(restored.first?.webViewModel.requestedURL?.path == primary.requestedURL?.path)
    }

}
