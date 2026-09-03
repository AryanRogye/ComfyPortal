//
//  TabManager.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI
import Combine
import WebKit

/// Manages a collection of tabs, each backed by its own `WebViewModel`.
@MainActor
@Observable
final class TabManager {

    var tabs: [WebViewModel] = []
    var activeTabIndex: Int = 0
    let tabRestoration = TabRestoration()

    /// The currently visible tab's view model.
    var activeTab: WebViewModel? {
        guard tabs.indices.contains(activeTabIndex) else { return nil }
        return tabs[activeTabIndex]
    }

    typealias RestorationResponse = (tabs: [WebViewModel], activeIndex: Int)

    init() {
        let response: RestorationResponse? = tabRestoration.restoreTabs()
        if let response {
            self.tabs = response.tabs
            self.activeTabIndex = response.activeIndex
        } else {
            addTab(switchTo: true)
        }
    }

    public func saveTabs() {
        tabRestoration.saveTabs(tabs: tabs, activeTabIndex: activeTabIndex)
    }

    // MARK: – Public API

    /// Creates a new tab and optionally switches to it.
    @discardableResult
    func addTab(switchTo: Bool = true) -> WebViewModel {
        let vm = WebViewModel()
        tabs.append(vm)
        if switchTo {
            activeTabIndex = tabs.count - 1
        }
        vm.loadHome()
        return vm
    }

    /// Closes the tab at the given index.
    func closeTab(at index: Int) {
        guard tabs.count > 1 else { return } // always keep at least one tab
        tabs.remove(at: index)

        // Adjust active index so we stay on a valid tab
        if activeTabIndex >= tabs.count {
            activeTabIndex = tabs.count - 1
        } else if activeTabIndex > index {
            activeTabIndex -= 1
        }
    }

    /// Switches to the tab at the given index.
    func switchTo(_ index: Int) {
        guard tabs.indices.contains(index) else { return }
        activeTabIndex = index
    }
}



struct SavedTab: Codable, Identifiable {
    let id: UUID
    let url: URL?
    let title: String
}

final class TabRestoration {
    private let tabsKey = "savedTabs"
    private let activeTabKey = "activeTabIndex"

    func saveTabs(tabs: [WebViewModel], activeTabIndex: Int) {
        let savedTabs = tabs.map { tab in
            SavedTab(
                id: tab.id,
                url: tab.webView.url,
                title: tab.pageTitle
            )
        }

        if let data = try? JSONEncoder().encode(savedTabs) {
            UserDefaults.standard.set(data, forKey: tabsKey)
        }

        UserDefaults.standard.set(activeTabIndex, forKey: activeTabKey)
    }

    public func restoreTabs() -> ([WebViewModel], Int)? {
        guard
            let data = UserDefaults.standard.data(forKey: tabsKey),
            let savedTabs = try? JSONDecoder().decode([SavedTab].self, from: data),
            !savedTabs.isEmpty
        else {
            return nil
        }

        var tabs = savedTabs.map { saved in
            let tab = WebViewModel()

            if let url = saved.url {
                tab.loadURL(url.absoluteString)
            } else {
                tab.loadHome()
            }

            return tab
        }

        let savedIndex = UserDefaults.standard.integer(forKey: activeTabKey)

        let activeTabIndex = min(
            savedIndex,
            max(tabs.count - 1, 0)
        )

        return (tabs, activeTabIndex)
    }
}
