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

    private let pinnedTabsKey: String
    private let tabsKey: String
    private let activeTabIDKey: String
    private let profile: BrowserProfile

    init(profile: BrowserProfile) {
        self.profile = profile
        self.pinnedTabsKey = "\(profile.name).pinnedTabs"
        self.tabsKey = "\(profile.name).savedTabs"
        self.activeTabIDKey = "\(profile.name).activeTabID"
    }

    func saveTabs(
        tabs: [RegularTab],
        pinnedTabs: [PinnedTab],
        activeTabID: WebViewModel.ID?
    ) {
        savePinned(tabs: pinnedTabs)
        saveRegular(tabs: tabs)
        UserDefaults.standard.set(activeTabID?.uuidString, forKey: activeTabIDKey)
    }

    func restorePinnedTabs(services: WebViewModelServices) -> [PinnedTab]? {
        restorePinnedTabsFromDefaults(services: services)
    }

    func restoreRegularTabs(services: WebViewModelServices) -> [RegularTab]? {
        restoreRegularTabsFromDefaults(services: services)
    }

    func restoreActiveTabID(
        pinnedTabs: [PinnedTab],
        tabs: [RegularTab],
    ) -> WebViewModel.ID? {
        let allTabs = tabs.map(\.webViewModel) + pinnedTabs.map(\.webViewModel)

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
            SavedTab(id: $0.id, url: $0.webViewModel.webView?.url ?? $0.webViewModel.requestedURL, title: $0.webViewModel.pageTitle)
        }

        if let data = try? JSONEncoder().encode(savedTabs) {
            UserDefaults.standard.set(data, forKey: tabsKey)
        }
    }
}

// MARK: - Restoring
extension TabRestoration {

    private func restorePinnedTabsFromDefaults(
        services: WebViewModelServices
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
                services: services,
                websiteDataStore: profile.websiteDataStore()
            )
            vm.loadURL(pinned.intialUrl.absoluteString)
            return PinnedTab(vm: vm)
        }
    }

    private func restoreRegularTabsFromDefaults(
        services: WebViewModelServices
    ) -> [RegularTab]? {
        guard let data = UserDefaults.standard.data(forKey: tabsKey),
              let savedTabs = try? JSONDecoder().decode([SavedTab].self, from: data)
        else {
            return nil
        }

        return savedTabs.map { saved in
            let vm = WebViewModel(
                id: saved.id,
                pageTitle: saved.title,
                services: services,
                websiteDataStore: profile.websiteDataStore()
            )
            if let url = saved.url {
                vm.loadURL(url.absoluteString)
            } else {
                vm.showNewTabPage()
            }
            return RegularTab(vm: vm)
        }
    }

}
