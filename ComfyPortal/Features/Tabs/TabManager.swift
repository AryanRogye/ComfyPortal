//
//  TabManager.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI
import WebKit


/// Manages a collection of tabs, each backed by its own `WebViewModel`.
@MainActor
@Observable
final class TabManager {

    private(set) var tabGroups: [TabGroup] = []
    private(set) var pinnedTabs: [PinnedTab] = []
    private(set) var tabs: [RegularTab] = []
    private(set) var activeTabID: WebViewModel.ID?

    private(set) var splitTabID: WebViewModel.ID?

    let networkFilteringService = NetworkFilteringService()
    let popupFilteringService = PopupFilteringService()

    private let tabRestoration = TabRestoration()

    /// The currently visible tab's view model.
    var activeTab: WebViewModel? {
        guard let activeTabID else { return nil }
        return allTabs.first { $0.id == activeTabID }
    }

    var splitTab: WebViewModel? {
        guard let splitTabID else { return nil }
        return allTabs.first { $0.id == splitTabID }
    }

    var groupedTabs: [WebViewModel] {
        tabGroups.flatMap(\.tabs).map(\.webViewModel)
    }

    var allTabs: [WebViewModel] {
        pinnedTabs.map(\.webViewModel) + tabs.map(\.webViewModel) + groupedTabs
    }

    var rawTabs: [any Tab] {
        tabs + pinnedTabs + tabGroups.flatMap(\.tabs)
    }

    var canCloseTab: Bool {
        allTabs.count > 1
    }

    let services: WebViewModelServices = .init(
        networkFilteringService: NetworkFilteringService(),
        popupFilteringService: PopupFilteringService(),
        searchCoordinator: SearchCoordinator()
    )

    init() {
        pinnedTabs = tabRestoration.restorePinnedTabs(services: services) ?? []
        tabs = tabRestoration.restoreRegularTabs(services: services) ?? []
        tabGroups = tabRestoration.restoreTabGroups(services: services) ?? []

        if allTabs.isEmpty {
            addTab(switchTo: true)
        } else {
            activeTabID = tabRestoration.restoreActiveTabID(
                pinnedTabs: pinnedTabs,
                tabs: tabs,
                tabGroups: tabGroups
            ) ?? allTabs.first?.id
        }
    }

#if DEBUG
    init(
        previewPinnedTabs: [PinnedTab],
        previewTabs: [RegularTab],
        previewTabGroups: [TabGroup],
        activeTabID: WebViewModel.ID?
    ) {
        pinnedTabs = previewPinnedTabs
        tabs = previewTabs
        tabGroups = previewTabGroups
        self.activeTabID = activeTabID ?? allTabs.first?.id
    }
#endif

    func toggleGroupOpening(_ group: TabGroup) {
        guard let index = tabGroups.firstIndex(where: { $0.id == group.id }) else { return }
        tabGroups[index].toggleIsOpen()
        saveTabs()
    }

    /// Renames a Group
    func renameGroup(_ group: TabGroup, to name: String) {
        guard let index = tabGroups.firstIndex(where: { $0.id == group.id }) else { return }
        tabGroups[index].changeName(name)
        saveTabs()
    }

    func saveTabs() {
        tabRestoration.saveTabs(
            pinnedTabs: pinnedTabs.filter { !$0.isPrivate },
            tabGroups: tabGroups.onlyPublic(),
            tabs: tabs.filter { !$0.isPrivate },
            activeTabID: activeTab?.isPrivate == false ? activeTabID : nil
        )
    }

    /// Creates a new tab and optionally switches to it.
    @discardableResult
    func addTab(isPrivate: Bool = false, switchTo: Bool = true) -> WebViewModel {
        let vm = WebViewModel(isPrivate: isPrivate, services: services)
        tabs.append(.init(vm: vm))
        if switchTo {
            activeTabID = vm.id
        }
        vm.loadHome()
        return vm
    }

    func close(tab: WebViewModel) {
        guard canCloseTab else { return }

        guard let closedIndex = allTabs.firstIndex(where: { $0.id == tab.id }) else {
            return
        }

        /// Remove from pinned
        pinnedTabs.removeAll { $0.id == tab.id }
        /// Remove from regular tabs
        tabs.removeAll { $0.id == tab.id }
        /// Remove from tab groups
        for index in tabGroups.indices {
            tabGroups[index].remove(tab.id)
        }

        tab.webView.configuration.userContentController.removeScriptMessageHandler(forName: "didVideoPlay")
        tab.webView.configuration.userContentController.removeScriptMessageHandler(forName: "didVideoStop")
        tab.webView.navigationDelegate = nil
        tab.webView.uiDelegate = nil


        if activeTabID == tab.id {
            // Closing the primary tab: promote the split partner if there is one,
            // otherwise fall back to picking the next available tab.
            if let splitTabID {
                activeTabID = splitTabID
                self.splitTabID = nil
            } else {
                let remainingTabs = allTabs
                let nextIndex = min(closedIndex, remainingTabs.count - 1)
                activeTabID = remainingTabs[nextIndex].id
            }
        } else if splitTabID == tab.id {
            // Closing the split partner while it's not the active tab:
            // just end split, active tab is untouched.
            splitTabID = nil
        }

        saveTabs()
    }

    func switchTo(_ tab: WebViewModel) {
        guard allTabs.contains(where: { $0.id == tab.id }) else { return }
        /// re-tapping the active tab is a no-op
        guard tab.id != activeTabID else { return }
        splitTabID = nil
        activeTabID = tab.id
    }
}

// MARK: - Context Menu Actions
extension TabManager {
    /// Enter Split on a tab
    func enterSplit(with tab: WebViewModel) {
        guard allTabs.contains(where: { $0.id == tab.id }), tab.id != activeTabID else { return }
        splitTabID = tab.id
    }

    /// Exit Split View
    func exitSplit() {
        splitTabID = nil
    }

    func move(_ tab: PinnedTab, fromGroup group: TabGroup, intoGroup: TabGroup) {
        guard group.id != intoGroup.id else { return }
        guard let fromIndex = tabGroups.firstIndex(where: { $0.id == group.id }) else { return }
        guard let toIndex = tabGroups.firstIndex(where: { $0.id == intoGroup.id }) else { return }

        /// Remove the pinned tab from the source group.
        tabGroups[fromIndex].tabs.removeAll(where: { $0.id == tab.id })

        /// Add the pinned tab to the destination group.
        tabGroups[toIndex].tabs.append(tab)

        if tabGroups[fromIndex].tabs.isEmpty {
            tabGroups.remove(at: fromIndex)
        }
        saveTabs()
    }

    func move(_ tab: WebViewModel, intoGroup group: TabGroup) {
        guard let groupIndex = tabGroups.firstIndex(where: { $0.id == group.id }) else { return }

        let pinned: PinnedTab?

        if let index = pinnedTabs.firstIndex(where: { $0.id == tab.id }) {
            pinned = pinnedTabs.remove(at: index)
        } else if let index = tabs.firstIndex(where: { $0.id == tab.id }) {
            pinned = tabs.removeAndGetPinned(at: index)
        } else {
            return
        }

        guard let pinned else { return }

        tabGroups[groupIndex].tabs.append(pinned)
        saveTabs()
    }

    /// Function Creates a TabGroup with default params
    func createTabGroup(_ tab: WebViewModel) {
        let pinned: PinnedTab?

        if let index = pinnedTabs.firstIndex(where: { $0.id == tab.id }) {
            pinned = pinnedTabs.remove(at: index)
        } else if let index = tabs.firstIndex(where: { $0.id == tab.id }) {
            pinned = tabs.removeAndGetPinned(at: index)
        } else {
            return
        }

        guard let pinned else { return }

        tabGroups.append(.init(tabs: [pinned]))
        saveTabs()
    }

    /// Function Removes Tab From Group and adds back to the pinned list
    func removeFromGroup(_ group: TabGroup, _ tab: PinnedTab) {
        guard let index = tabGroups.firstIndex(where: { $0.id == group.id }) else { return }
        if let pinned = tabGroups[index].remove(tab.id) {
            pinnedTabs.append(pinned)
        }
        if tabGroups[index].tabs.isEmpty {
            tabGroups.remove(at: index)
        }
        saveTabs()
    }

    /// Function Unpins a tab and ads it to the regular tabs
    func unpinTab(_ tab: WebViewModel) {
        guard let index = pinnedTabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tabs.append(pinnedTabs.removeAndGetRegular(at: index))
        saveTabs()
    }

    /// Function pins a regular tab to the pinned section
    func pinTab(_ tab: WebViewModel) {
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        if let pinned = tabs.removeAndGetPinned(at: index) {
            pinnedTabs.append(pinned)
        }
        saveTabs()
    }

    /// Unpin Tab if is in Group and adds it to the regular tabs
    func unpinGroupedTab(_ tab: WebViewModel, inGroup group: TabGroup) {
        guard let index = tabGroups.firstIndex(where: { $0.id == group.id }) else { return }
        if let pinned = tabGroups[index].remove(tab.id) {
            tabs.append(.init(vm: pinned.webViewModel))
        }
        if tabGroups[index].tabs.isEmpty {
            tabGroups.remove(at: index)
        }
        saveTabs()
    }

    /// Function removes a tab group and adds all its tabs to the pinned list
    func deleteTabGroup(_ group: TabGroup) {
        guard let index = tabGroups.firstIndex(where: { $0.id == group.id }) else { return }
        let tabs = tabGroups[index].tabs
        tabGroups.remove(at: index)
        pinnedTabs.append(contentsOf: tabs)
        saveTabs()
    }

    /// Function Returns a Pinned Tab in either a Pinned or TabGroup View back to its initial Url
    func returnToPinnedPage(_ tab: WebViewModel) {
        if let index = pinnedTabs.firstIndex(where: { $0.id == tab.id }) {
            let pinned = pinnedTabs[index]
            pinned.webViewModel.loadURL(pinned.initialUrl.absoluteString)
        }
        else if let pinned = tabGroups
            .lazy
            .flatMap(\.tabs)
            .first(where: { $0.id == tab.id }) {
            pinned.webViewModel.loadURL(pinned.initialUrl.absoluteString)
        }
    }

    /// Creates a copy of the tab for opening in a new window.
    /// Regular tabs duplicate their current page normally.
    /// Pinned tabs duplicate the page they are currently viewing rather than their original pinned page.
    func openInNewWindow(_ tab: WebViewModel) {
        if let index = tabs.firstIndex(where: { $0.id == tab.id }) {
            tabs.insert(tabs[index].duplicate(), at: index + 1)
        } else if let index = pinnedTabs.firstIndex(where: { $0.id == tab.id }) {
            /// Duplicate In Place
            if let duplicate = pinnedTabs[index].duplicateInPlace() {
                pinnedTabs.insert(duplicate, at: index + 1)
            } else {
                return
            }
        } else {
            return
        }
        saveTabs()
    }

    /// Creates a copy of the grouped tab for opening in a new window,
    /// duplicating the page it is currently viewing rather than its original pinned page.
    func openInNewWindow(_ tab: WebViewModel, inGroup group: TabGroup) {
        guard let index = tabGroups.firstIndex(where: { $0.id == group.id }) else { return }
        guard let pinnedIndex = tabGroups[index].tabs.firstIndex(where: { $0.id == tab.id }) else { return }

        if let pinned = tabGroups[index].tabs[pinnedIndex].duplicateInPlace() {
            tabGroups[index].tabs.insert(pinned, at: pinnedIndex + 1)
        } else {
            return
        }
        saveTabs()
    }

    /// Duplicates a regular or pinned tab and inserts the duplicate immediately after the original.
    func duplicateTab(_ tab: WebViewModel) {
        if let index = tabs.firstIndex(where: { $0.id == tab.id }) {
            tabs.insert(tabs[index].duplicate(), at: index + 1)
        } else if let index = pinnedTabs.firstIndex(where: { $0.id == tab.id }) {
            pinnedTabs.insert(pinnedTabs[index].duplicate(), at: index + 1)
        } else {
            return
        }
        saveTabs()
    }

    /// Duplicates a tab in the tabGroup and inserts the duplicate immediately after the original.
    func duplicateTab(_ tab: WebViewModel, inGroup group: TabGroup) {
        guard let index = tabGroups.firstIndex(where: { $0.id == group.id }) else { return }
        guard let pinnedIndex = tabGroups[index].tabs.firstIndex(where: { $0.id == tab.id }) else { return }

        tabGroups[index].tabs.insert(tabGroups[index].tabs[pinnedIndex].duplicate(), at: pinnedIndex + 1)
        saveTabs()
    }

    /// Duplicates a TabGroup and inserts the duplicate immediately after the original.
    func duplicateTabGroup(_ group: TabGroup) {
        guard let index = tabGroups.firstIndex(where: { $0.id == group.id }) else { return }
        tabGroups.insert(tabGroups[index].duplicate(), at: index + 1)
        saveTabs()
    }
}

// MARK: - Reordering
extension TabManager {
    func reorderTabs(difference: ReorderDifference<ReorderableTab.ID, TabCollectionID>) {
        moveTabs(
            ids: difference.sources,
            to: difference.destination.collectionID,
            at: difference.destination.position
        )
    }

    func moveTabs(_ tabs: [ReorderableTab], to collectionID: TabCollectionID) {
        moveTabs(ids: tabs.map(\.id), to: collectionID, at: .end)
    }

    func reorderableTabs(ids: [ReorderableTab.ID]) -> [ReorderableTab] {
        ids.compactMap { id in
            if let tab = tabs.first(where: { $0.id == id }) {
                return .regular(tab)
            }
            if let tab = pinnedTabs.first(where: { $0.id == id }) {
                return .pinned(tab)
            }
            if let tab = tabGroups.lazy.flatMap(\.tabs).first(where: { $0.id == id }) {
                return .pinned(tab)
            }
            return nil
        }
    }

    private func moveTabs(
        ids: [ReorderableTab.ID],
        to collectionID: TabCollectionID,
        at position: ReorderDifference<ReorderableTab.ID, TabCollectionID>.Destination.Position
    ) {
        guard !ids.isEmpty else { return }

        let originalPinnedTabs = pinnedTabs
        let originalTabs = tabs
        let originalTabGroups = tabGroups

        var movedTabs: [ReorderableTab] = []
        for sourceID in ids {
            guard let tab = removeTabForReordering(id: sourceID) else {
                restoreCollections(
                    pinnedTabs: originalPinnedTabs,
                    tabs: originalTabs,
                    tabGroups: originalTabGroups
                )
                return
            }
            movedTabs.append(tab)
        }

        let didInsert: Bool
        switch collectionID {
        case .regular:
            didInsert = insert(
                movedTabs.map(\.regularTab),
                into: &tabs,
                at: position
            )

        case .pinned:
            guard let movedPinnedTabs = pinnedTabs(from: movedTabs) else {
                restoreCollections(
                    pinnedTabs: originalPinnedTabs,
                    tabs: originalTabs,
                    tabGroups: originalTabGroups
                )
                return
            }
            didInsert = insert(
                movedPinnedTabs,
                into: &pinnedTabs,
                at: position
            )

        case .group(let groupID):
            guard let movedPinnedTabs = pinnedTabs(from: movedTabs) else {
                restoreCollections(
                    pinnedTabs: originalPinnedTabs,
                    tabs: originalTabs,
                    tabGroups: originalTabGroups
                )
                return
            }
            guard let groupIndex = tabGroups.index(groupID: groupID) else {
                restoreCollections(
                    pinnedTabs: originalPinnedTabs,
                    tabs: originalTabs,
                    tabGroups: originalTabGroups
                )
                return
            }
            didInsert = insert(
                movedPinnedTabs,
                into: &tabGroups[groupIndex].tabs,
                at: position
            )
        }

        guard didInsert else {
            restoreCollections(
                pinnedTabs: originalPinnedTabs,
                tabs: originalTabs,
                tabGroups: originalTabGroups
            )
            return
        }

        tabGroups.removeAll { $0.tabs.isEmpty }
        saveTabs()
    }

    private func removeTabForReordering(id: ReorderableTab.ID) -> ReorderableTab? {
        if let index = tabs.firstIndex(where: { $0.id == id }) {
            return .regular(tabs.remove(at: index))
        }

        if let index = pinnedTabs.index(tabID: id) {
            return .pinned(pinnedTabs.remove(at: index))
        }

        guard let groupIndex = tabGroups.index(tabID: id),
              let tab = tabGroups[groupIndex].remove(id) else {
            return nil
        }
        return .pinned(tab)
    }

    private func pinnedTabs(from tabs: [ReorderableTab]) -> [PinnedTab]? {
        let convertedTabs = tabs.compactMap(\.pinnedTab)
        return convertedTabs.count == tabs.count ? convertedTabs : nil
    }

    private func insert<TabItem: Tab>(
        _ tabs: [TabItem],
        into destination: inout [TabItem],
        at position: ReorderDifference<ReorderableTab.ID, TabCollectionID>.Destination.Position
    ) -> Bool {
        switch position {
        case .before(let destinationID):
            guard let destinationIndex = destination.firstIndex(where: { $0.id == destinationID }) else {
                return false
            }
            destination.insert(contentsOf: tabs, at: destinationIndex)

        case .end:
            destination.append(contentsOf: tabs)
        }

        return true
    }

    private func restoreCollections(
        pinnedTabs: [PinnedTab],
        tabs: [RegularTab],
        tabGroups: [TabGroup]
    ) {
        self.pinnedTabs = pinnedTabs
        self.tabs = tabs
        self.tabGroups = tabGroups
    }

}
