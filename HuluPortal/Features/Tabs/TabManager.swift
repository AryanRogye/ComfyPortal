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

    var allTabs: [WebViewModel] {
        pinnedTabs.map(\.webViewModel) + tabs.map(\.webViewModel)
    }

    var canCloseTab: Bool {
        pinnedTabs.count + tabs.count > 1
    }

    init() {
        pinnedTabs = tabRestoration.restorePinnedTabs(with: networkFilteringService) ?? []
        tabs = tabRestoration.restoreRegularTabs(with: networkFilteringService) ?? []
        tabGroups = tabRestoration.restoreTabGroups(with: networkFilteringService) ?? []

        if pinnedTabs.isEmpty && tabs.isEmpty {
            addTab(switchTo: true)
        } else {
            activeTabID = tabRestoration.restoreActiveTabID(
                pinnedTabs: pinnedTabs,
                tabs: tabs,
                tabGroups: tabGroups
            ) ?? allTabs.first?.id
        }
    }

    func unpinTab(_ tab: WebViewModel) {
        guard let index = pinnedTabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tabs.append(pinnedTabs.removeAndGetRegular(at: index))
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

    // MARK: – Public API
    func reorderTabs(difference: ReorderDifference<UUID, ReorderableSingleCollectionIdentifier>) {
        guard let sourceID = difference.sources.first else { return }
        guard let sourceIndex = pinnedTabs.index(tabID: sourceID) else { return }

        switch difference.destination.position {
        case .before(let destinationID):
            guard let destinationIndex = pinnedTabs.index(tabID: destinationID) else {
                return
            }

            let tab = pinnedTabs.remove(at: sourceIndex)

            let adjustedIndex =
            sourceIndex < destinationIndex
            ? destinationIndex - 1
            : destinationIndex

            pinnedTabs.insert(tab, at: adjustedIndex)

        case .end:
            let tab = pinnedTabs.remove(at: sourceIndex)
            pinnedTabs.append(tab)
        }

        saveTabs()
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
