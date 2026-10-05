//
//  TabManager.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import Foundation

@Observable
@MainActor
final class TabManager {

    private(set) var tabs: [RegularTab] = []
    private(set) var activeTabID: WebViewModel.ID?

    var activeRawTab: any Tab? {
        tabs.first(where: { $0.id == activeTab?.id })
    }

    /// The currently visible tab's view model.
    var activeTab: WebViewModel? {
        guard let activeTabID else { return nil }
        return allTabs.first { $0.id == activeTabID }
    }

    private let tabRestoration = TabRestoration()

    var allTabs: [WebViewModel] {
        tabs.map(\.webViewModel)
    }

    let services = WebViewModelServices(
        networkFilteringService: NetworkFilteringService(),
        popupFilteringService: PopupFilteringService(),
        searchCoordinator: SearchCoordinator()
    )

    init() {

        tabs = tabRestoration.restoreRegularTabs(services: services) ?? []


        if allTabs.isEmpty {
            addTab(switchTo: true)
        } else {
            activeTabID = tabRestoration.restoreActiveTabID(
                tabs: tabs,
            ) ?? allTabs.first?.id
        }
    }

    func saveTabs() {
        tabRestoration.saveTabs(
            tabs: tabs.filter { !$0.isPrivate },
            activeTabID: activeTab?.isPrivate == false ? activeTabID : nil
        )
    }

    func switchTo(tab: any Tab) {
        self.activeTabID = tab.webViewModel.id
        self.activeTab?.loadPageColor()
    }

    func closeTab(tab: any Tab) {
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else {
            return
        }

        if tabs.indices.contains(index - 1) {
            switchTo(tab: tabs[index - 1])
        } else if tabs.indices.contains(index + 1) {
            switchTo(tab: tabs[index + 1])
        }

        tabs.remove(at: index)
    }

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
}
