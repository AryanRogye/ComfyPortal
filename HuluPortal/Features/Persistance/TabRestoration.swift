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

    private let pinnedTabsKey = "pinnedTabs"
    private let tabsKey = "savedTabs"
    private let activeTabIDKey = "activeTabID"
    private let legacyActiveTabIndexKey = "activeTabIndex"

    func saveTabs(
        pinnedTabs: [PinnedTab],
        tabs: [RegularTab],
        activeTabID: WebViewModel.ID?
    ) {
        savePinned(tabs: pinnedTabs)
        saveRegular(tabs: tabs)
        UserDefaults.standard.set(activeTabID?.uuidString, forKey: activeTabIDKey)
    }

    func restorePinnedTabs(with networkFilteringService: NetworkFilteringService) -> [PinnedTab]? {
        restorePinnedTabsFromDefaults(with: networkFilteringService)
    }

    func restoreRegularTabs(with networkFilteringService: NetworkFilteringService) -> [RegularTab]? {
        restoreRegularTabsFromDefaults(with: networkFilteringService)
    }

    func restoreActiveTabID(
        pinnedTabs: [PinnedTab],
        tabs: [RegularTab]
    ) -> WebViewModel.ID? {
        let allTabs = pinnedTabs.map(\.webViewModel) + tabs.map(\.webViewModel)

        if let savedValue = UserDefaults.standard.string(forKey: activeTabIDKey),
           let savedID = UUID(uuidString: savedValue),
           allTabs.contains(where: { $0.id == savedID }) {
            return savedID
        }

        let legacyIndex = UserDefaults.standard.integer(forKey: legacyActiveTabIndexKey)
        if tabs.indices.contains(legacyIndex) {
            return tabs[legacyIndex].id
        }

        return allTabs.first?.id
    }
}

// MARK: - Saving
extension TabRestoration {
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
    private func restorePinnedTabsFromDefaults(with networkFilteringService: NetworkFilteringService) -> [PinnedTab]? {
        guard let data = UserDefaults.standard.data(forKey: pinnedTabsKey),
              let pinnedTabs = try? JSONDecoder().decode([SavedPinnedTab].self, from: data)
        else {
            return nil
        }

        return pinnedTabs.compactMap { pinned in
            let vm = WebViewModel(
                id: pinned.id,
                pageTitle: pinned.title,
                networkFilteringService: networkFilteringService
            )
            vm.loadURL(pinned.intialUrl.absoluteString)
            return PinnedTab(vm: vm)
        }
    }

    private func restoreRegularTabsFromDefaults(with networkFilteringService: NetworkFilteringService) -> [RegularTab]? {
        guard let data = UserDefaults.standard.data(forKey: tabsKey),
              let savedTabs = try? JSONDecoder().decode([SavedTab].self, from: data)
        else {
            return nil
        }

        return savedTabs.map { saved in
            let vm = WebViewModel(id: saved.id, pageTitle: saved.title, networkFilteringService: networkFilteringService)
            if let url = saved.url {
                vm.loadURL(url.absoluteString)
            } else {
                vm.loadHome()
            }
            return RegularTab(vm: vm)
        }
    }

}
