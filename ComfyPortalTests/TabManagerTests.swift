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
        manager.pinTab(original)
        let pinned = try #require(manager.pinnedTabs.first)

        let url = try #require(URL(string: "https://example.com"))
        manager.loadUrlOnLaunch(url)
        let regularID = try #require(manager.activeTabID)
        manager.switchTo(tab: pinned)
        manager.closeActiveTab()

        #expect(manager.pinnedTabs.map(\.id) == [pinned.id])
        #expect(manager.pinnedTabs.first { $0.id == pinned.id }?.isHibernated == true)
        #expect(manager.activeTabID == regularID)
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

    @Test func `Splitting an unknown tab does not change managed tabs`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.tabs.first)
        let foreign = RegularTab(vm: WebViewModel(isPrivate: false, services: manager.services))

        manager.splitTab(foreign)

        #expect(manager.tabs.first?.split == nil)
        #expect(foreign.split == nil)
        #expect(manager.tabs.count == 1)
        #expect(manager.activeTabID == tab.id)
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
        let foreign = WebViewModel(isPrivate: false, services: manager.services)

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

    @Test func `Unpinning at index zero puts the tab first in the regular tabs`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let first = try #require(manager.tabs.first)

        try await Task.sleep(for: .milliseconds(150))
        let second = try #require(manager.addTab())

        #expect(manager.pinTab(first))
        #expect(manager.tabs.map(\.id) == [second.id])

        let pinned = try #require(manager.pinnedTabs.first { $0.id == first.id })
        #expect(manager.unPinTab(pinned, at: 0))
        #expect(manager.tabs.map(\.id) == [first.id, second.id])
        #expect(manager.pinnedTabs.isEmpty)
    }

    @Test func `Pinning without an index appends to the pinned tabs`() async throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let first = try #require(manager.tabs.first)

        try await Task.sleep(for: .milliseconds(150))
        let second = try #require(manager.addTab())

        #expect(manager.pinTab(first, ignoreLastAddedTab: true))
        let secondTab = try #require(manager.tabs.first { $0.id == second.id })
        #expect(manager.pinTab(secondTab, ignoreLastAddedTab: true))

        #expect(manager.pinnedTabs.map(\.id) == [first.id, second.id])
        #expect(manager.tabs.count == 1)
    }

    @Test func `Pinning a split tab is refused so its split pane is not dropped`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.tabs.first)
        manager.splitTab(tab)
        let splitTab = try #require(manager.tabs.first { $0.id == tab.id })

        #expect(manager.pinTab(splitTab) == false)
        #expect(manager.pinnedTabs.isEmpty)
        #expect(manager.tabs.first { $0.id == tab.id }?.split != nil)
    }

    @Test func `Unpinning an index past the end appends`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try #require(manager.tabs.first)
        manager.pinTab(tab, ignoreLastAddedTab: true)
        let pinned = try #require(manager.pinnedTabs.first)

        #expect(manager.unPinTab(pinned, at: 99))
        #expect(manager.tabs.last?.id == tab.id)
    }

}
