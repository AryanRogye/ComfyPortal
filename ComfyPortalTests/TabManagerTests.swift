import Foundation
import Testing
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
        let foreign = RegularTab(vm: WebViewModel(isPrivate: false, services: manager.services))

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

    @Test func `Closing a pinned tab hibernates it and selects a regular tab`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let original = try #require(manager.tabs.first)
        manager.pinTab(original)
        let pinned = try #require(manager.pinnedTabs.first)

        let url = try #require(URL(string: "https://example.com"))
        manager.loadUrlOnLaunch(url)
        let regularID = try #require(manager.activeTabID)
        manager.switchTo(tab: pinned)
        manager.closeActiveTab()

        #expect(manager.pinnedTabs.map(\.id) == [pinned.id])
        #expect(pinned.isHibernated)
        #expect(manager.activeTabID == regularID)
    }
}
