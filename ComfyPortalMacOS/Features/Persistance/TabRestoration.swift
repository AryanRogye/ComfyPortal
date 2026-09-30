//
//  TabRestoration.swift
//  ComfyPortal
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
        tabs: [RegularTab],
        activeTabID: WebViewModel.ID?
    ) {
        saveRegular(tabs: tabs)
        UserDefaults.standard.set(activeTabID?.uuidString, forKey: activeTabIDKey)
    }

    func restoreRegularTabs(services: WebViewModelServices) -> [RegularTab]? {
        restoreRegularTabsFromDefaults(services: services)
    }

    func restoreActiveTabID(
        tabs: [RegularTab],
    ) -> WebViewModel.ID? {
        let allTabs = tabs.map(\.webViewModel)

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
    private func saveRegular(tabs: [RegularTab]) {
        let savedTabs = tabs.map {
            SavedTab(id: $0.id, url: $0.webViewModel.webView.url ?? $0.webViewModel.requestedURL, title: $0.webViewModel.pageTitle)
        }

        if let data = try? JSONEncoder().encode(savedTabs) {
            UserDefaults.standard.set(data, forKey: tabsKey)
        }
    }
}

// MARK: - Restoring
extension TabRestoration {
    private func restoreRegularTabsFromDefaults(
        services: WebViewModelServices
    ) -> [RegularTab]? {
        guard let data = UserDefaults.standard.data(forKey: tabsKey),
              let savedTabs = try? JSONDecoder().decode([SavedTab].self, from: data)
        else {
            return nil
        }

        return savedTabs.map { saved in
            let vm = WebViewModel(id: saved.id, pageTitle: saved.title, services: services)
            if let url = saved.url {
                vm.loadURL(url.absoluteString)
            } else {
                vm.loadHome()
            }
            return RegularTab(vm: vm)
        }
    }

}
