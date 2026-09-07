//
//  TabRestoration.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import Foundation
import WebKit

@MainActor
final class TabRestoration {

    private let tabGroupsKey = "tabGroups"
    private let pinnedTabsKey = "pinnedTabs"
    private let tabsKey = "savedTabs"
    private let activeTabIDKey = "activeTabID"

    func saveTabs(
        pinnedTabs: [PinnedTab],
        tabGroups: [TabGroup],
        tabs: [RegularTab],
        activeTabID: WebViewModel.ID?
    ) {
        savePinned(tabs: pinnedTabs)
        saveRegular(tabs: tabs)
        saveTabGroups(tabs: tabGroups)
        UserDefaults.standard.set(activeTabID?.uuidString, forKey: activeTabIDKey)
    }

    func restorePinnedTabs(networkFilteringService: NetworkFilteringService, popupFilteringService: PopupFilteringService) -> [PinnedTab]? {
        restorePinnedTabsFromDefaults(networkFilteringService: networkFilteringService, popupFilteringService: popupFilteringService)
    }

    func restoreRegularTabs(networkFilteringService: NetworkFilteringService, popupFilteringService: PopupFilteringService) -> [RegularTab]? {
        restoreRegularTabsFromDefaults(networkFilteringService: networkFilteringService, popupFilteringService: popupFilteringService)
    }

    func restoreTabGroups(networkFilteringService: NetworkFilteringService, popupFilteringService: PopupFilteringService) -> [TabGroup]? {
        restoreTabGroupsFromDefaults(networkFilteringService: networkFilteringService, popupFilteringService: popupFilteringService)
    }

    func restoreActiveTabID(
        pinnedTabs: [PinnedTab],
        tabs: [RegularTab],
        tabGroups: [TabGroup]
    ) -> WebViewModel.ID? {
        let allTabs = pinnedTabs.map(\.webViewModel) + tabs.map(\.webViewModel) + tabGroups.flatMap(\.tabs).map(\.webViewModel)

        if let savedValue = UserDefaults.standard.string(forKey: activeTabIDKey),
           let savedID = UUID(uuidString: savedValue),
           allTabs.contains(where: { $0.id == savedID }) {
            return savedID
        }

        return allTabs.first?.id
    }
}

// MARK: - Saving
extension TabRestoration {
    private func saveTabGroups(tabs: [TabGroup]) {
        let savedGroups = tabs.map {
            SavedTabGroups(id: $0.id, name: $0.name, isOpen: $0.isOpen, tabs: $0.tabs.map {
                SavedPinnedTab(id: $0.id, intialUrl: $0.initialUrl, title: $0.initialPageTitle)
            })
        }
        if let data = try? JSONEncoder().encode(savedGroups) {
            UserDefaults.standard.set(data, forKey: tabGroupsKey)
        }
    }

    private func savePinned(tabs: [PinnedTab]) {
        let savedTabs = tabs.map {
            SavedPinnedTab(id: $0.id, intialUrl: $0.initialUrl, title: $0.initialPageTitle)
        }
        if let data = try? JSONEncoder().encode(savedTabs) {
            UserDefaults.standard.set(data, forKey: pinnedTabsKey)
        }
    }

    private func saveRegular(tabs: [RegularTab]) {
        let savedTabs = tabs.map {
            SavedTab(id: $0.id, url: $0.webViewModel.webView.url, title: $0.webViewModel.pageTitle)
        }

        if let data = try? JSONEncoder().encode(savedTabs) {
            UserDefaults.standard.set(data, forKey: tabsKey)
        }
    }
}

// MARK: - Restoring
extension TabRestoration {

    private func restoreTabGroupsFromDefaults(
        networkFilteringService: NetworkFilteringService,
        popupFilteringService: PopupFilteringService
    ) -> [TabGroup]? {
        guard let data = UserDefaults.standard.data(forKey: tabGroupsKey),
              let tabGroups = try? JSONDecoder().decode([SavedTabGroups].self, from: data)
        else {
            return nil
        }

        return tabGroups.map { group in
            let tabGroup = TabGroup(
                id: group.id,
                name: group.name,
                isOpen: group.isOpen,
                tabs: group.tabs.compactMap { pinned in
                    let vm = WebViewModel(
                        id: pinned.id,
                        pageTitle: pinned.title,
                        networkFilteringService: networkFilteringService,
                        popupFilteringService: popupFilteringService
                    )
                    vm.loadURL(pinned.intialUrl.absoluteString)
                    return PinnedTab(vm: vm)
                }
            )
            return tabGroup
        }
    }

    private func restorePinnedTabsFromDefaults(
        networkFilteringService: NetworkFilteringService,
        popupFilteringService: PopupFilteringService
    ) -> [PinnedTab]? {
        guard let data = UserDefaults.standard.data(forKey: pinnedTabsKey),
              let pinnedTabs = try? JSONDecoder().decode([SavedPinnedTab].self, from: data)
        else {
            return nil
        }

        return pinnedTabs.compactMap { pinned in
            let vm = WebViewModel(
                id: pinned.id,
                pageTitle: pinned.title,
                networkFilteringService: networkFilteringService,
                popupFilteringService: popupFilteringService
            )
            vm.loadURL(pinned.intialUrl.absoluteString)
            return PinnedTab(vm: vm)
        }
    }

    private func restoreRegularTabsFromDefaults(
        networkFilteringService: NetworkFilteringService,
        popupFilteringService: PopupFilteringService
    ) -> [RegularTab]? {
        guard let data = UserDefaults.standard.data(forKey: tabsKey),
              let savedTabs = try? JSONDecoder().decode([SavedTab].self, from: data)
        else {
            return nil
        }

        return savedTabs.map { saved in
            let vm = WebViewModel(id: saved.id, pageTitle: saved.title, networkFilteringService: networkFilteringService, popupFilteringService: popupFilteringService)
            if let url = saved.url {
                vm.loadURL(url.absoluteString)
            } else {
                vm.loadHome()
            }
            return RegularTab(vm: vm)
        }
    }

}
