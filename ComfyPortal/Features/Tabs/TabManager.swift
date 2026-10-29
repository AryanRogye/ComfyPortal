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

    var allTabs: [WebViewModel] {
        tabs.map(\.webViewModel)
    }

    var rawTabs: [any Tab] {
        tabs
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

        if allTabs.isEmpty {
            addTab(switchTo: true)
        } else {
            activeTabID = tabRestoration.restoreActiveTabID(
                tabs: tabs,
            ) ?? allTabs.first?.id
        }
    }

#if DEBUG
    init(
        previewPinnedTabs: [PinnedTab],
        previewTabs: [RegularTab],
        activeTabID: WebViewModel.ID?
    ) {
        pinnedTabs = previewPinnedTabs
        tabs = previewTabs
        self.activeTabID = activeTabID ?? allTabs.first?.id
    }
#endif

    func saveTabs() {
        tabRestoration.saveTabs(
            pinnedTabs: pinnedTabs.filter { !$0.isPrivate },
            tabs: tabs.filter { !$0.isPrivate },
            activeTabID: activeTab?.isPrivate == false ? activeTabID : nil
        )
    }

    /// Creates a new tab and optionally switches to it.
    @discardableResult
    func addTab(isPrivate: Bool = false, switchTo: Bool = true, url: String? = nil) -> WebViewModel {
        let vm = WebViewModel(isPrivate: isPrivate, services: services)
        tabs.append(.init(vm: vm))
        if switchTo {
            activeTabID = vm.id
        }
        if let url {
            vm.loadURL(url)
        } else {
            vm.loadHome()
        }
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

    /// Function Returns a Pinned Tab in either a Pinned or TabGroup View back to its initial Url
    func returnToPinnedPage(_ tab: WebViewModel) {
        if let index = pinnedTabs.firstIndex(where: { $0.id == tab.id }) {
            let pinned = pinnedTabs[index]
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
}
