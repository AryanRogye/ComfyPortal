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

    // MARK: - Pinned Tab Groups

    /// Adds a regular tab with a url, so it can be pinned
    private func addPinnableTab(to manager: TabManager, _ address: String = "https://example.com") throws -> RegularTab {
        let vm = try #require(manager.addTab(switchTo: false, ignoreLastAddedTab: true, loadingUrl: URL(string: address)))
        return try #require(manager.tabs.first { $0.id == vm.id })
    }

    @Test func `Creating a group moves the tab into an expanded group`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try addPinnableTab(to: manager)
        manager.pinTab(tab)
        let pinned = try #require(manager.pinnedTabs.first)

        let groupID = try #require(manager.createPinnedTabGroup(named: "Dev", containing: pinned))

        let group = try #require(manager.pinnedTabGroups.first)
        #expect(group.id == groupID)
        #expect(group.name == "Dev")
        #expect(group.isExpanded)
        #expect(group.tabs.map(\.id) == [tab.id])
        #expect(manager.pinnedTabs.isEmpty)
        #expect(manager.location(ofTabWithID: tab.id) == .pinnedGroup(groupID))
        #expect(manager.allTabs.contains { $0.id == tab.id })
    }

    @Test func `Only one group is expanded at a time`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let first = try #require(manager.createPinnedTabGroup(containing: try addPinnableTab(to: manager)))
        let second = try #require(manager.createPinnedTabGroup(containing: try addPinnableTab(to: manager)))

        #expect(manager.pinnedTabGroups.map(\.isExpanded) == [false, true])

        manager.togglePinnedTabGroupExpansion(withID: first)
        #expect(manager.pinnedTabGroups.first { $0.id == first }?.isExpanded == true)
        #expect(manager.pinnedTabGroups.first { $0.id == second }?.isExpanded == false)

        manager.togglePinnedTabGroupExpansion(withID: first)
        #expect(manager.pinnedTabGroups.allSatisfy { !$0.isExpanded })
    }

    @Test func `A regular tab moves into a group at the given index and the regular tabs stay non empty`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let firstTab = try addPinnableTab(to: manager)
        let groupID = try #require(manager.createPinnedTabGroup(containing: firstTab))
        let secondTab = try addPinnableTab(to: manager)

        #expect(manager.moveTab(withID: secondTab.id, to: .pinnedGroup(groupID), at: 0))

        #expect(manager.pinnedTabGroups.first?.tabs.map(\.id) == [secondTab.id, firstTab.id])
        #expect(!manager.tabs.isEmpty)
        #expect(!manager.tabs.contains { $0.id == secondTab.id })
    }

    @Test func `A split tab can not join a group`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let groupID = try #require(manager.createPinnedTabGroup(containing: try addPinnableTab(to: manager)))
        let splitTab = try addPinnableTab(to: manager)
        manager.splitTab(splitTab)

        #expect(!manager.moveTab(withID: splitTab.id, to: .pinnedGroup(groupID)))
        #expect(manager.location(ofTabWithID: splitTab.id) == .regular)
    }

    @Test func `An emptied group stays during a drag and is removed afterwards`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try addPinnableTab(to: manager)
        let groupID = try #require(manager.createPinnedTabGroup(containing: tab))

        #expect(manager.moveTab(withID: tab.id, to: .pinned, removingEmptyGroups: false))
        #expect(manager.pinnedTabGroups.map(\.id) == [groupID])
        #expect(manager.pinnedTabGroups.first?.tabs.isEmpty == true)

        /// dragging back into the kept group still works
        #expect(manager.moveTab(withID: tab.id, to: .pinnedGroup(groupID), removingEmptyGroups: false))
        #expect(manager.moveTab(withID: tab.id, to: .regular, at: 0, removingEmptyGroups: false))

        manager.removeEmptyPinnedTabGroups()
        #expect(manager.pinnedTabGroups.isEmpty)
        #expect(manager.tabs.first?.id == tab.id)
    }

    @Test func `Unpinning the last tab of a group removes the group`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try addPinnableTab(to: manager)
        manager.createPinnedTabGroup(containing: tab)
        let grouped = try #require(manager.pinnedTabGroups.first?.tabs.first)

        #expect(manager.unPinTab(grouped))

        #expect(manager.pinnedTabGroups.isEmpty)
        #expect(manager.location(ofTabWithID: tab.id) == .regular)
    }

    @Test func `Ungrouping appends the group's tabs to the pinned tabs`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let pinnedTab = try addPinnableTab(to: manager)
        manager.pinTab(pinnedTab)
        let groupedTab = try addPinnableTab(to: manager)
        let groupID = try #require(manager.createPinnedTabGroup(containing: groupedTab))

        manager.ungroupPinnedTabGroup(withID: groupID)

        #expect(manager.pinnedTabGroups.isEmpty)
        #expect(manager.pinnedTabs.map(\.id) == [pinnedTab.id, groupedTab.id])
    }

    @Test func `Deleting a group with the active tab closes its tabs and selects a regular tab`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try addPinnableTab(to: manager)
        let groupID = try #require(manager.createPinnedTabGroup(containing: tab))
        let grouped = try #require(manager.pinnedTabGroups.first?.tabs.first)
        manager.switchTo(tab: grouped)
        #expect(manager.activeTabID == tab.id)

        manager.deletePinnedTabGroup(withID: groupID)

        #expect(manager.pinnedTabGroups.isEmpty)
        #expect(!manager.allTabs.contains { $0.id == tab.id })
        #expect(manager.activeTabID == manager.tabs.first?.id)
    }

    @Test func `Closing a grouped tab hibernates it and keeps it in the group`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let tab = try addPinnableTab(to: manager)
        let groupID = try #require(manager.createPinnedTabGroup(containing: tab))
        let grouped = try #require(manager.pinnedTabGroups.first?.tabs.first)

        manager.closeTab(tab: grouped)

        #expect(manager.location(ofTabWithID: tab.id) == .pinnedGroup(groupID))
        #expect(manager.pinnedTabGroups.first?.tabs.first?.isHibernated == true)
    }

    @Test func `Renaming a group ignores blank names`() throws {
        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let groupID = try #require(manager.createPinnedTabGroup(named: "AI", containing: try addPinnableTab(to: manager)))

        manager.renamePinnedTabGroup(withID: groupID, to: "   ")
        #expect(manager.pinnedTabGroups.first?.name == "AI")

        manager.renamePinnedTabGroup(withID: groupID, to: " Work ")
        #expect(manager.pinnedTabGroups.first?.name == "Work")
    }
}
