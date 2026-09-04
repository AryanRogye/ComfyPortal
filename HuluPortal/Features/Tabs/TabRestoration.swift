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
        pinnedTabs: [WebViewModel],
        tabs: [WebViewModel],
        activeTabID: WebViewModel.ID?
    ) {
        save(pinnedTabs, forKey: pinnedTabsKey)
        save(tabs, forKey: tabsKey)
        UserDefaults.standard.set(activeTabID?.uuidString, forKey: activeTabIDKey)
    }

    func restorePinnedTabs(with networkFilteringService: NetworkFilteringService) -> [WebViewModel]? {
        restoreTabs(forKey: pinnedTabsKey, with: networkFilteringService)
    }

    func restoreTabs(with networkFilteringService: NetworkFilteringService) -> [WebViewModel]? {
        restoreTabs(forKey: tabsKey, with: networkFilteringService)
    }

    func restoreActiveTabID(
        pinnedTabs: [WebViewModel],
        tabs: [WebViewModel]
    ) -> WebViewModel.ID? {
        let allTabs = pinnedTabs + tabs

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

    private func save(_ tabs: [WebViewModel], forKey key: String) {
        let savedTabs = tabs.map {
            SavedTab(id: $0.id, url: $0.webView.url, title: $0.pageTitle)
        }

        if let data = try? JSONEncoder().encode(savedTabs) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func restoreTabs(forKey key: String, with networkFilteringService: NetworkFilteringService) -> [WebViewModel]? {
        guard
            let data = UserDefaults.standard.data(forKey: key),
            let savedTabs = try? JSONDecoder().decode([SavedTab].self, from: data)
        else {
            return nil
        }

        return savedTabs.map { saved in
            let tab = WebViewModel(id: saved.id, pageTitle: saved.title, networkFilteringService: networkFilteringService)
            if let url = saved.url {
                tab.loadURL(url.absoluteString)
            } else {
                tab.loadHome()
            }
            return tab
        }
    }
}
