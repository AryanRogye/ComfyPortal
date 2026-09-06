//
//  TabManager.swift
//  HuluPortal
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
    let networkFilteringService = NetworkFilteringService()

    private let tabRestoration = TabRestoration()

    /// The currently visible tab's view model.
    var activeTab: WebViewModel? {
        guard let activeTabID else { return nil }
        return allTabs.first { $0.id == activeTabID }
    }

    var groupedTabs: [WebViewModel] {
        tabGroups.flatMap(\.tabs).map(\.webViewModel)
    }

    var allTabs: [WebViewModel] {
        pinnedTabs.map(\.webViewModel) + tabs.map(\.webViewModel) + groupedTabs
    }

    var canCloseTab: Bool {
        allTabs.count > 1
    }

    init() {
        pinnedTabs = tabRestoration.restorePinnedTabs(with: networkFilteringService) ?? []
        tabs = tabRestoration.restoreRegularTabs(with: networkFilteringService) ?? []
        tabGroups = tabRestoration.restoreTabGroups(with: networkFilteringService) ?? []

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

    /// Function Unpins a tab and ads it to the regular tabs
    func unpinTab(_ tab: WebViewModel) {
        guard let index = pinnedTabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tabs.append(pinnedTabs.removeAndGetRegular(at: index))
        saveTabs()
    }

    func toggleGroupOpening(_ group: TabGroup) {
        guard let index = tabGroups.firstIndex(where: { $0.id == group.id }) else { return }
        tabGroups[index].toggleIsOpen()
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

    /// Renames a Group
    func renameGroup(_ group: TabGroup, to name: String) {
        guard let index = tabGroups.firstIndex(where: { $0.id == group.id }) else { return }
        tabGroups[index].changeName(name)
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

    func pinTab(_ tab: WebViewModel) {
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        if let pinned = tabs.removeAndGetPinned(at: index) {
            pinnedTabs.append(pinned)
        }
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
        let vm = WebViewModel(isPrivate: isPrivate, networkFilteringService: networkFilteringService)
        tabs.append(.init(vm: vm))
        if switchTo {
            activeTabID = vm.id
        }
        vm.loadHome()
        return vm
    }

    func close(tab: WebViewModel) {
        guard canCloseTab else { return }

        let tabsBeforeClosing = allTabs
        guard let closedIndex = tabsBeforeClosing.firstIndex(where: { $0.id == tab.id }) else {
            return
        }

        pinnedTabs.removeAll { $0.id == tab.id }
        tabs.removeAll { $0.id == tab.id }
        for index in tabGroups.indices {
            tabGroups[index].remove(tab.id)
        }

        if activeTabID == tab.id {
            let remainingTabs = allTabs
            let nextIndex = min(closedIndex, remainingTabs.count - 1)
            activeTabID = remainingTabs[nextIndex].id
        }

        saveTabs()
    }

    func switchTo(_ tab: WebViewModel) {
        guard allTabs.contains(where: { $0.id == tab.id }) else { return }
        activeTabID = tab.id
    }
}

// MARK: - Reordering
extension TabManager {
    func reorderTabs(difference: ReorderDifference<PinnedTab.ID, TabCollectionID>) {
        guard !difference.sources.isEmpty else { return }

        let originalPinnedTabs = pinnedTabs
        let originalTabGroups = tabGroups

        var movedTabs: [PinnedTab] = []
        for sourceID in difference.sources {
            guard let tab = removeTabForReordering(id: sourceID) else {
                pinnedTabs = originalPinnedTabs
                tabGroups = originalTabGroups
                return
            }
            movedTabs.append(tab)
        }

        let didInsert: Bool
        switch difference.destination.collectionID {
        case .pinned:
            didInsert = insert(
                movedTabs,
                into: &pinnedTabs,
                at: difference.destination.position
            )

        case .group(let groupID):
            guard let groupIndex = tabGroups.index(groupID: groupID) else {
                pinnedTabs = originalPinnedTabs
                tabGroups = originalTabGroups
                return
            }
            didInsert = insert(
                movedTabs,
                into: &tabGroups[groupIndex].tabs,
                at: difference.destination.position
            )
        }

        guard didInsert else {
            pinnedTabs = originalPinnedTabs
            tabGroups = originalTabGroups
            return
        }

        tabGroups.removeAll { $0.tabs.isEmpty }
        saveTabs()
    }

    private func removeTabForReordering(id: PinnedTab.ID) -> PinnedTab? {
        if let index = pinnedTabs.index(tabID: id) {
            return pinnedTabs.remove(at: index)
        }

        guard let groupIndex = tabGroups.index(tabID: id) else { return nil }
        return tabGroups[groupIndex].remove(id)
    }

    private func insert(
        _ tabs: [PinnedTab],
        into destination: inout [PinnedTab],
        at position: ReorderDifference<PinnedTab.ID, TabCollectionID>.Destination.Position
    ) -> Bool {
        switch position {
        case .before(let destinationID):
            guard let destinationIndex = destination.index(tabID: destinationID) else {
                return false
            }
            destination.insert(contentsOf: tabs, at: destinationIndex)

        case .end:
            destination.append(contentsOf: tabs)
        }

        return true
    }

}
