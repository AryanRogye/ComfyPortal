//
//  TabManager.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import Foundation
import WebKit
import LoggingCore
import UniformTypeIdentifiers
import Deinit

@Observable
@MainActor
final class TabManager {

    private(set) var closedUrls: [ClosedTab] = []
    private let maxClosedUrls = 50

    private(set) var tabs: [RegularTab] = []
    private(set) var pinnedTabs: [PinnedTab] = []
    /// Named groups of pinned tabs, shown between the pinned and regular tabs.
    /// Their tabs are not in `pinnedTabs`, use `allPinnedTabs` to see every pinned tab.
    private(set) var pinnedTabGroups: [PinnedTabGroup] = []
    var tabsBeingWorkedOnInBackground: [WebViewModel] {
        allTabs.filter(\.isWorkingInBackground)
    }

    private(set) var activeTabID: WebViewModel.ID?

    private var lastAddedTab: Date? = nil

    private(set) var isMCPCallActive: Bool = false

    var activeRawTab: any Tab? {
        tabs.first(where: { $0.id == activeTab?.id }) ?? allPinnedTabs.first(where: { $0.id == activeTab?.id })
    }

    /// The currently visible tab's view model.
    var activeTab: WebViewModel? {
        guard let activeTabID else { return nil }
        return allTabs.first { $0.id == activeTabID }
    }

    private let tabRestoration = TabRestoration()
    public let tabExpiration = TabExpirationManager()

    var allTabs: [WebViewModel] {
        tabs.map(\.webViewModel) + allPinnedTabs.map(\.webViewModel)
    }

    /// The plain pinned tabs followed by the tabs inside every pinned group
    var allPinnedTabs: [PinnedTab] {
        pinnedTabs + pinnedTabGroups.flatMap(\.tabs)
    }

    let tabSwitcher = TabSwitcher()

    let services = WebViewModelServices(
        networkFilteringService: NetworkFilteringService(),
        popupFilteringService: PopupFilteringService(),
        searchCoordinator: SearchCoordinator()
    )

    init() {
        /// `TabManager` is created while `AppDelegate` initializes, before the run
        /// loop starts, so anything autoreleased here lands in the app's outermost
        /// pool, which never drains. WebKit/AppKit autorelease each new `WKWebView`,
        /// so without this pool the web views of tabs hibernated at launch never deinit.
        autoreleasepool {
            /// if we're ui testing dont restore
            if ProcessInfo.processInfo.environment["UI_TESTING"] != "1" {
                tabs = tabRestoration.restoreRegularTabs(services: services) ?? []
                pinnedTabs = tabRestoration.restorePinnedTabs(services: services) ?? []
                pinnedTabGroups = tabRestoration.restorePinnedTabGroups(services: services) ?? []

                /// only one group can be expanded at a time
                if let expandedID = pinnedTabGroups.first(where: \.isExpanded)?.id {
                    for i in pinnedTabGroups.indices {
                        pinnedTabGroups[i].isExpanded = pinnedTabGroups[i].id == expandedID
                    }
                }

                /// restoring tabs shouldnt count its search focused
                tabs.forEach { $0.webViewModel.isSearchFocused = false }
                allPinnedTabs.forEach { $0.webViewModel.isSearchFocused = false }
            }


            if allTabs.isEmpty {
                addTab(switchTo: true)
            } else {
                activeTabID = tabRestoration.restoreActiveTabID(
                    pinnedTabs: allPinnedTabs,
                    tabs: tabs,
                ) ?? allTabs.first?.id
                hibernateAllPinned()
                for tab in tabs {
                    if tab.id == activeTabID { continue }
                    tab.webViewModel.lastActiveAt = .now
                    tab.webViewModel.hibernate()
                    tab.webViewModel.loadFaviconWithoutOpening()
                }
                for tab in allPinnedTabs {
                    if tab.id == activeTabID { continue }
                    tab.webViewModel.hibernate()
                    tab.webViewModel.loadFaviconWithoutOpening(tab.initialUrl)
                }
                if let activeRawTab {
                    tabSwitcher.storeTabSwitch(activeRawTab)
                }
            }
        }

        tabExpiration.assignClosures(
            onGetTabs: { [weak self] in
                guard let self else { return [] }
                return self.tabs
            },
            onCloseTab: { [weak self] tab in
                guard let self else { return }
                if self.tabs.count == 1 { return }
                if self.activeTabID == tab.id { return }
                self.closeTab(tab: tab)
            }
        )
    }

    /// Function Saves Tabs to `TabRestoration`
    func saveTabs() {
        guard ProcessInfo.processInfo.environment["UI_TESTING"] != "1" else { return }
        tabRestoration.saveTabs(
            tabs: tabs.filter { !$0.isPrivate },
            pinnedTabs: pinnedTabs,
            pinnedTabGroups: pinnedTabGroups,
            activeTabID: activeTab?.isPrivate == false ? activeTabID : nil
        )
    }

    /// Function is triggered by clicking on another tab
    func switchTo(tab: any Tab) {
        guard allTabs.contains(where: { $0.id == tab.id }) else { return }
        /// re-tapping the active tab is a no-op
        guard tab.id != activeTabID else { return }

        let vm = tab.webViewModel

        if vm.isHibernated {
            if let pinnedTab = tab as? PinnedTab {
                vm.wake(initialUrl: pinnedTab.initialUrl)
            } else {
                vm.wake()
            }
        }

        activateTab(tab)
    }

    private func activateTab(_ tab: any Tab) {
        let destination = tab.webViewModel

        /// Set the last activeTab to enter picture to picture

        if let regularTab = activeRawTab as? RegularTab {
            regularTab.enterPictureInPicture()
        } else {
            activeTab?.enterPictureInPicture()
        }

        /// set the last used to be now only if its not the
        /// only regular tab alive
        activeTab?.lastActiveAt = .now

        /// Set activeTab to the destination
        activeTabID = destination.id

        /// Activate Extensions
        destination.activateExtension()

        /// Exit PIP if we have to
        destination.exitPictureInPicture()

        /// Store into the tab switch
        tabSwitcher.storeTabSwitch(tab)

        /// Restore the Tab Switcher Logic
        tabSwitcher.tabSwitcherIndex = 0

        /// we set to nil so when focused set to nil
        destination.lastActiveAt = nil

        /// Load PID
        destination.loadPID()


        /// load the page color
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard self?.activeTabID == destination.id else { return }
            /// Focus the webview on loading
            destination.webView?.focus()
            /// Grab Color
            destination.updateWebAppearance()
        }
    }

    /// Function is called by `Command W` to close the tab
    func closeActiveTab() {
        guard let activeTabID else { return }
        guard let activeTab else { return }
        activeTab.exitPictureInPicture()
        if let pinned = allPinnedTabs.first(where: { $0.id == activeTabID }) {
            /// this means that the tab is in the pinned tab
            /// we can hibernate the tab
            hibernate(pinned)
            return
        }
        if tabs.count == 1 { return }
        guard let tab = tabs.first(where: { $0.id == activeTabID }) else { return }
        closeTab(tab: tab)
    }

    /// Function is called to close a tab
    /// will never show up on a pinned tab so we dont have to check this case
    func closeTab(tab: any Tab) {

        if allPinnedTabs.contains(where: { $0.id == tab.id }) {
            /// this means that the tab is in the pinned tab
            /// we can hibernate the tab
            hibernate(tab)
            return
        }

        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else {
            return
        }

        /// Only if the selected tab is getting closed do we move
        if let activeTab {
            if activeTab.id == tabs[index].webViewModel.id {
                if tabs.indices.contains(index - 1) {
                    switchTo(tab: tabs[index - 1])
                } else if tabs.indices.contains(index + 1) {
                    switchTo(tab: tabs[index + 1])
                }
            }
        }

        let vm = tabs[index].webViewModel

        if let split = tabs[index].split {
            cleanUpWebView(split.webViewModel)
        }

        /// We store in internal history for command z behavior
        /// A hibernated tab (for example one restored at launch and never opened)
        /// has no `webView`, so fall back to the URL the tab still remembers.
        if let url = vm.webView?.url ?? vm.currentURL ?? vm.requestedURL {
            closedUrls.append(.init(index: index, url: url, displayTitle: vm.pageTitle, closedAt: .now))

            /// Drop the oldest entries so reopen history stays capped at `maxClosedUrls`
            if closedUrls.count > maxClosedUrls {
                closedUrls.removeFirst(closedUrls.count - maxClosedUrls)
            }
        }

        /// cleanup to do while closing a `WKWebView`
        cleanUpWebView(vm)

        /// Remove tab switch from the history
        tabSwitcher.removeTabSwitch(tabs[index])
        tabs.remove(at: index)
    }

    /// Releases the WebKit delegates and related resources owned by a tab.
    private func cleanUpWebView(_ tab: WebViewModel) {
        if let webView = tab.webView {
            DeinitRegistry.shouldDeinit(webView)
            DeinitRegistry.shouldDeinit(tab)
        }
        tab.webView?.onFocus = nil
        tab.webView?.pendingClick = nil
        tab.webView?.stopLoading()
        tab.webView?.loadHTMLString("", baseURL: nil)
        tab.webView?.navigationDelegate = nil
        tab.webView?.uiDelegate = nil
        tab.webView?.onFocus = nil
        /// The `WebView.Coordinator` is registered as a script message handler
        /// (comfyPasswordManager, notificationPermission). WebKit retains handlers
        /// strongly and the Coordinator retains the `WebViewModel`, which retains the
        /// web view, so every handler must be removed or the tab never deinits.
        tab.webView?.configuration.userContentController.removeAllScriptMessageHandlers()
        tab.popupPresenter.closeAll()
        tab.closeExtension()
    }

    /// Function reloads the active tab
    /// used by `Command R` and pressing the reload button
    func reloadActiveTab() {
        guard let activeRawTab else { return }
        if let regular = activeRawTab as? RegularTab {
           regular.reloadTab()
        } else {
            activeRawTab.webViewModel.reload()
        }
    }

    /// Function is called when the browser is opened with a `URL`
    func loadUrlOnLaunch(_ url: URL) {
        let vm = WebViewModel(isPrivate: false, services: services)
        vm.loadURL(url)

        let tab = RegularTab(vm: vm)
        tabs.append(tab)
        activateTab(tab)
        lastAddedTab = .now
    }

    /// Function creates a new tab
    /// Function also handles adding that newly created tab into the tab switcher history
    /// - isPrivate: Hanldes what to do if the tab we create is private or not
    /// - switchTo: If set to true once done creating we switch to this tab
    /// - loadingUrl: Only called by 1 function which is when browser is opened by url
    @discardableResult
    func addTab(
        isPrivate: Bool = false,
        switchTo: Bool = true,
        ignoreLastAddedTab: Bool = false,
        loadingUrl: URL? = nil,
        loadingWhatsNew: Bool = false,
        loadingSearch: String? = nil,
        onTabCreated: ((any Tab?) -> Void) = { _ in }
    ) -> WebViewModel? {

        if !ignoreLastAddedTab {
            if let lastAddedTab {
                let now = Date.now
                if now.timeIntervalSince(lastAddedTab) <= 0.1 {
                    return nil
                }
            }
        }

        let vm = WebViewModel(isPrivate: isPrivate, services: services)

        let tab = RegularTab(vm: vm)
        tabs.append(tab)

        if switchTo {
            activateTab(tab)
        } else {
            /// background tabs lastActive becomes now
            vm.lastActiveAt = .now
        }

        if loadingWhatsNew {
            vm.showWhatsNewPage()
        } else {
            if let loadingSearch {
                vm.loadURL(loadingSearch)
            } else {
                if let loadingUrl {
                    vm.loadURL(loadingUrl)
                } else {
                    vm.showNewTabPage()
                }
            }
        }
        lastAddedTab = .now

        onTabCreated(tabs.first(where: { $0.webViewModel.id == vm.id }))
        return vm
    }

    /// Function handles resetting zoom
    public func resetZoom() {
        guard let activeRawTab else { return }
        if let regular = activeRawTab as? RegularTab {
            regular.resetZoom()
        } else {
            activeRawTab.webViewModel.webView?.pageZoom = 1
        }
    }

    /// Function handles zooming the current active tab in
    public func zoomCurrentTabIn() {
        guard let activeRawTab else { return }
        if let regular = activeRawTab as? RegularTab {
            regular.zoomFocusedTabIn(by: 0.25)
        } else {
            activeRawTab.webViewModel.webView?.pageZoom += 0.25
        }
    }

    /// Function handles zooming the current active tab out
    public func zoomCurrentTabOut() {
        guard let activeRawTab else { return }

        if let regular = activeRawTab as? RegularTab {
            regular.zoomFocusedTabOut(by: 0.25)
        } else {
            guard let webView = activeRawTab.webViewModel.webView else { return }
            webView.pageZoom = max(0.25, webView.pageZoom - 0.25)
        }
    }

    /// Function makes the selected index in the tab switcher active
    public func applyTabSwitch() {
        let index = tabSwitcher.tabSwitcherIndex
        let tabSwitcherTabs = tabSwitcher.tabsSwitchedTo

        if tabSwitcherTabs.indices.contains(index) {
            let tab = tabSwitcherTabs[index]

            if let pinned = allPinnedTabs.first(where: { $0.id == tab.id }) {
                switchTo(tab: pinned)
            }
            if let regular = tabs.first(where: { $0.id == tab.id }) {
                switchTo(tab: regular)
            }
        }
    }

    public func activateFindOnPage() {
        guard let activeRawTab else { return }
        if let regular = activeRawTab as? RegularTab {
            regular.activateFindOnPage()
        } else {
            activeRawTab.webViewModel.activateFindOnPage()
        }
    }

    private func tab(forID id: String) throws -> (any Tab)? {
        guard let id = UUID(uuidString: id) else {
            throw MCPPageError(
                message: "Cant Create UUID For The Tab"
            )
        }

        let tab = tabs.first(where: { $0.id == id })
        return tab ?? allPinnedTabs.first(where: { $0.id == id })
    }

    private func tab(forID id: UUID) -> (any Tab)? {
        let tab = tabs.first(where: { $0.id == id })
        return tab ?? allPinnedTabs.first(where: { $0.id == id })
    }

    private func webView(forID tabID: String) throws -> WKWebView {
        guard let id = UUID(uuidString: tabID) else {
            throw MCPPageError(
                message: "Cant Create UUID For The Tab"
            )
        }
        guard let tab = tab(forID: id) else {
            throw MCPPageError(
                message: "Cant Find Tab"
            )
        }
        guard let webView = tab.webViewModel.webView else {
            throw MCPPageError(
                message: "Something went wrong getting the tab WKWebView"
            )
        }

        return webView
    }
}

// MARK: - Split Tabs
extension TabManager {
    func splitTab(_ tab: any Tab) {
        /// make sure tab is a regular tab + a split tab doesnt already exist
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }), tabs[index].split == nil else { return }
        /// create split tab and load home
        let split = WebViewModel(isPrivate: tabs[index].isPrivate, services: services)
        split.loadHome()
        /// assign it
        tabs[index].split = SplitTabState(webViewModel: split)
        print("Created New Split Tab")
    }

    func unsplitTab(_ tab: any Tab) {
        /// make sure tab is a regular tab + a split tab doesnt already exist
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }), tabs[index].split != nil else { return }
        /// remove the split
        guard let split = tabs[index].split else { return }
        cleanUpWebView(split.webViewModel)
        if let webView = split.webViewModel.webView {
            DeinitRegistry.shouldDeinit(split.webViewModel)
            DeinitRegistry.shouldDeinit(webView)
        }
        tabs[index].split = nil
    }

    /// Closes one pane, cleaning up only the web view that will be discarded.
    /// not used, TODO: Plan how to close pane smoothly, right now as intended command w or close
    /// closes both regular and split
    func closePane(_ pane: WebViewModel, in tabID: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == tabID }), let split = tabs[index].split else { return }

        if pane === tabs[index].webViewModel {
            cleanUpWebView(pane)
            tabs[index].webViewModel = split.webViewModel
            tabs[index].split = nil
            if activeTabID == tabID {
                activeTabID = tabs[index].id
            }
        } else if pane === split.webViewModel {
            cleanUpWebView(split.webViewModel)
            tabs[index].split = nil
        }
    }
}

// MARK: - Tab Behavior
extension TabManager {

    /// Closed Tab Related
    struct ClosedTab: Identifiable, Hashable, Sendable {
        let id = UUID()
        let index: Int
        let url: URL
        let displayTitle: String
        let closedAt: Date

        init(index: Int, url: URL, displayTitle: String, closedAt: Date) {
            self.index = index
            self.url = url
            self.displayTitle = displayTitle
            self.closedAt = closedAt
        }
    }
    public func openLastClosedTab() {
        /// grab the last closed tab
        guard let last = closedUrls.last else { return }

        /// see if this index is still available in the regular tabs

        let tab = RegularTab(vm: .init(services: services))
        tab.webViewModel.loadURL(last.url)
        tab.webViewModel.lastActiveAt = .now

        self.tabs.insert(tab, at: min(last.index, tabs.count))
        self.closedUrls.removeLast()
    }


    /// Moving Tab Left Right
    public func cycleTabLeft() {
        guard let activeTabID else { return }
        if let index = tabs.firstIndex(where: { $0.id == activeTabID }) {
            let newIndex = (index - 1 + tabs.count) % tabs.count
            switchTo(tab: tabs[newIndex])
            return
        }

        if let pinnedList = pinnedTabList(containingTabWithID: activeTabID),
           let index = pinnedList.firstIndex(where: { $0.id == activeTabID }) {
            let newIndex = (index - 1 + pinnedList.count) % pinnedList.count
            switchTo(tab: pinnedList[newIndex])
        }
    }
    public func cycleTabRight() {
        guard let activeTabID else { return }
        if let index = tabs.firstIndex(where: { $0.id == activeTabID }) {
            let newIndex = (index + 1) % tabs.count
            switchTo(tab: tabs[newIndex])
            return
        }

        if let pinnedList = pinnedTabList(containingTabWithID: activeTabID),
           let index = pinnedList.firstIndex(where: { $0.id == activeTabID }) {
            let newIndex = (index + 1) % pinnedList.count
            switchTo(tab: pinnedList[newIndex])
        }
    }

    public func beginBackgroundTabWork(tabID: String) throws {
        guard let tab = try tab(forID: tabID) else { return }
        tab.webViewModel.isWorkingInBackground = true
    }

    public func endBackgroundTabWork(tabID: String) throws {
        guard let tab = try tab(forID: tabID) else { return }
        tab.webViewModel.isWorkingInBackground = false
    }
}

// MARK: - Dragging
extension TabManager {
    public func movePinnedLeft(_ index: Int) {
        guard index > 0 else { return }
        pinnedTabs.swapAt(index, index - 1)
    }
    public func movePinnedRight(_ index: Int) {
        guard index < pinnedTabs.count else { return }
        pinnedTabs.swapAt(index, index + 1)
    }
    public func moveRegularLeft(_ index: Int) {
        guard index > 0 else { return }
        tabs.swapAt(index, index - 1)
    }
    public func moveRegularRight(_ index: Int) {
        guard index < tabs.count else { return }
        tabs.swapAt(index, index + 1)
    }
    public func movePinnedGroupTabLeft(inGroupWithID groupID: UUID, _ index: Int) {
        guard index > 0, let groupIndex = pinnedTabGroups.firstIndex(where: { $0.id == groupID }) else { return }
        pinnedTabGroups[groupIndex].tabs.swapAt(index, index - 1)
    }
    public func movePinnedGroupTabRight(inGroupWithID groupID: UUID, _ index: Int) {
        guard let groupIndex = pinnedTabGroups.firstIndex(where: { $0.id == groupID }),
              index + 1 < pinnedTabGroups[groupIndex].tabs.count else { return }
        pinnedTabGroups[groupIndex].tabs.swapAt(index, index + 1)
    }
}

// MARK: - Pinning
extension TabManager {

    /// Hibernates all pinned tabs
    private func hibernateAllPinned() {
        /// empty for now
    }

    /// Function handles hibernating the selected tab and switching to the next
    /// best tab
    /// will only work on Pinned Tabs
    /// Hibernation means that we unload all the `WKWebView`s resources
    /// when the `WKWebView` is woken up again, we load the url that we pinned with
    func hibernate(_ tab: any Tab) {
        /// the tab's neighbors are in the same list, `pinnedTabs` or its group
        guard let pinnedList = pinnedTabList(containingTabWithID: tab.id),
              let index = pinnedList.firstIndex(where: { $0.id == tab.id }) else {
            return
        }

        let vm = pinnedList[index].webViewModel

        if activeTabID == vm.id {
            if pinnedList.indices.contains(index - 1) && !pinnedList[index - 1].isHibernated {
                switchTo(tab: pinnedList[index - 1])
            } else if pinnedList.indices.contains(index + 1) && !pinnedList[index + 1].isHibernated {
                switchTo(tab: pinnedList[index + 1])
            } else if let firstRegularTab = tabs.first {
                switchTo(tab: firstRegularTab)
            } else {
                return
            }
        }

        vm.hibernate()
        tabSwitcher.removeTabSwitch(tab)
    }

    /// Function hanldes UnPinning a tab, from `pinnedTabs` or from a pinned group.
    /// If the tab is marked as hibernated then `moveTab` wakes it before adding it back to the tabs
    ///
    /// - index: where the tab lands in `tabs`, `nil` appends it.
    ///   Dragging a pinned tab out passes `0` so it lands right next to the pinned area
    /// - removingEmptyGroups: a drag passes `false` so the group the tab left stays
    ///   until mouse up, see `removeEmptyPinnedTabGroups`
    /// - returns: `true` if the tab moved
    @discardableResult
    func unPinTab(_ tab: any Tab, at insertionIndex: Int? = nil, removingEmptyGroups: Bool = true) -> Bool {
        guard location(ofTabWithID: tab.id) != .regular else { return false }
        return moveTab(
            withID: tab.id,
            to: .regular,
            at: insertionIndex,
            removingEmptyGroups: removingEmptyGroups
        )
    }

    /// Function handles pinning a regular tab
    ///
    /// Split tabs are refused because `PinnedTab` only keeps the main pane,
    /// the split pane would be dropped.
    /// Tabs without a url are refused because `PinnedTab` needs one.
    ///
    /// - index: where the tab lands in `pinnedTabs`, `nil` appends it
    /// - returns: `true` if the tab moved
    @discardableResult
    func pinTab(_ tab: any Tab, at insertionIndex: Int? = nil, ignoreLastAddedTab: Bool = false) -> Bool {
        guard location(ofTabWithID: tab.id) == .regular else { return false }
        return moveTab(
            withID: tab.id,
            to: .pinned,
            at: insertionIndex,
            ignoreLastAddedTab: ignoreLastAddedTab
        )
    }

    /// Which list holds the tab, `nil` if `TabManager` doesn't know it
    func location(ofTabWithID id: UUID) -> TabLocation? {
        if tabs.contains(where: { $0.id == id }) {
            return .regular
        }
        if pinnedTabs.contains(where: { $0.id == id }) {
            return .pinned
        }
        if let group = pinnedTabGroups.first(where: { $0.tabs.contains(where: { $0.id == id }) }) {
            return .pinnedGroup(group.id)
        }
        return nil
    }

    /// Moves a tab between the regular tabs, the pinned tabs and the pinned groups.
    /// Every pin, unpin and group transfer goes through here so the rules live in one place:
    ///
    /// - Split tabs and tabs without a url can't become pinned, `PinnedTab` keeps
    ///   only the main pane and needs a url.
    /// - A pinned tab that becomes regular is woken if it was hibernated.
    /// - The regular tabs are never left empty, a new tab is added in the background.
    ///
    /// ```
    /// moveTab(withID: id, to: .pinnedGroup(devID), at: 0)  // first tab of Dev
    /// moveTab(withID: id, to: .regular, at: 0)             // first regular tab
    /// ```
    ///
    /// - insertionIndex: index in the destination list, `nil` appends
    /// - removingEmptyGroups: when `false` a group the tab left stays even if empty
    /// - returns: `true` if the tab moved
    @discardableResult
    func moveTab(
        withID id: UUID,
        to destination: TabLocation,
        at insertionIndex: Int? = nil,
        removingEmptyGroups: Bool = true,
        ignoreLastAddedTab: Bool = true
    ) -> Bool {
        guard let source = location(ofTabWithID: id), source != destination else { return false }
        if case .pinnedGroup(let groupID) = destination,
           !pinnedTabGroups.contains(where: { $0.id == groupID }) {
            return false
        }

        if destination == .regular {
            guard let pinned = removePinnedTab(withID: id) else { return false }
            let vm = pinned.webViewModel
            if vm.isHibernated {
                vm.wake(initialUrl: pinned.initialUrl)
            }
            vm.lastActiveAt = .now
            tabs.insert(RegularTab(vm: vm), at: min(insertionIndex ?? tabs.count, tabs.count))
        } else {
            let pinned: PinnedTab
            if source == .regular {
                guard let index = tabs.firstIndex(where: { $0.id == id }),
                      tabs[index].split == nil,
                      let newPinned = tabs.removeAndGetPinned(at: index) else {
                    return false
                }
                pinned = newPinned
            } else {
                guard let removed = removePinnedTab(withID: id) else { return false }
                pinned = removed
            }

            switch destination {
            case .pinned:
                pinnedTabs.insert(pinned, at: min(insertionIndex ?? pinnedTabs.count, pinnedTabs.count))
            case .pinnedGroup(let groupID):
                guard let groupIndex = pinnedTabGroups.firstIndex(where: { $0.id == groupID }) else { return false }
                let groupTabCount = pinnedTabGroups[groupIndex].tabs.count
                pinnedTabGroups[groupIndex].tabs.insert(pinned, at: min(insertionIndex ?? groupTabCount, groupTabCount))
            case .regular:
                break
            }

            if tabs.isEmpty {
                addTab(switchTo: false, ignoreLastAddedTab: ignoreLastAddedTab)
            }
        }

        if removingEmptyGroups {
            removeEmptyPinnedTabGroups()
        }
        saveTabs()
        return true
    }

    /// Takes a tab out of `pinnedTabs` or out of its group. An emptied group is kept.
    private func removePinnedTab(withID id: UUID) -> PinnedTab? {
        if let index = pinnedTabs.firstIndex(where: { $0.id == id }) {
            return pinnedTabs.remove(at: index)
        }
        for groupIndex in pinnedTabGroups.indices {
            if let index = pinnedTabGroups[groupIndex].tabs.firstIndex(where: { $0.id == id }) {
                return pinnedTabGroups[groupIndex].tabs.remove(at: index)
            }
        }
        return nil
    }

    /// The list a pinned tab sits in: `pinnedTabs`, or the tabs of its group.
    /// Used where a tab's neighbors matter, like cycling and hibernating.
    private func pinnedTabList(containingTabWithID id: UUID) -> [PinnedTab]? {
        if pinnedTabs.contains(where: { $0.id == id }) {
            return pinnedTabs
        }
        return pinnedTabGroups.first(where: { $0.tabs.contains(where: { $0.id == id }) })?.tabs
    }
}

// MARK: - Pinned Tab Groups
extension TabManager {

    /// Creates a group holding `tab` and expands it. The tab can come from the
    /// regular tabs, the pinned tabs or another group.
    ///
    /// - returns: the new group's id, `nil` if the tab can't be pinned
    @discardableResult
    func createPinnedTabGroup(named name: String = "New Group", containing tab: any Tab) -> UUID? {
        let group = PinnedTabGroup(
            name: name,
            color: .colorForNewGroup(existingGroupCount: pinnedTabGroups.count),
            tabs: []
        )
        pinnedTabGroups.append(group)

        guard moveTab(withID: tab.id, to: .pinnedGroup(group.id), removingEmptyGroups: false) else {
            pinnedTabGroups.removeAll { $0.id == group.id }
            return nil
        }

        removeEmptyPinnedTabGroups()
        expandPinnedTabGroup(withID: group.id)
        return group.id
    }

    /// Empty or whitespace names are ignored
    func renamePinnedTabGroup(withID id: UUID, to name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let index = pinnedTabGroups.firstIndex(where: { $0.id == id }) else { return }
        pinnedTabGroups[index].name = name
        saveTabs()
    }

    func setColor(_ color: PinnedTabGroupColor, forPinnedTabGroupWithID id: UUID) {
        guard let index = pinnedTabGroups.firstIndex(where: { $0.id == id }) else { return }
        pinnedTabGroups[index].color = color
        saveTabs()
    }

    /// Expands the group and collapses every other one, only one group is open at a time
    func expandPinnedTabGroup(withID id: UUID) {
        guard pinnedTabGroups.contains(where: { $0.id == id }) else { return }
        for i in pinnedTabGroups.indices {
            pinnedTabGroups[i].isExpanded = pinnedTabGroups[i].id == id
        }
        saveTabs()
    }

    func collapsePinnedTabGroup(withID id: UUID) {
        guard let index = pinnedTabGroups.firstIndex(where: { $0.id == id }) else { return }
        pinnedTabGroups[index].isExpanded = false
        saveTabs()
    }

    func togglePinnedTabGroupExpansion(withID id: UUID) {
        guard let group = pinnedTabGroups.first(where: { $0.id == id }) else { return }
        if group.isExpanded {
            collapsePinnedTabGroup(withID: id)
        } else {
            expandPinnedTabGroup(withID: id)
        }
    }

    /// Removes the group and appends its tabs to `pinnedTabs`
    func ungroupPinnedTabGroup(withID id: UUID) {
        guard let index = pinnedTabGroups.firstIndex(where: { $0.id == id }) else { return }
        let group = pinnedTabGroups.remove(at: index)
        pinnedTabs.append(contentsOf: group.tabs)
        saveTabs()
    }

    /// Removes the group and closes its tabs. If the active tab was in it,
    /// the first regular tab becomes active.
    func deletePinnedTabGroup(withID id: UUID) {
        guard let index = pinnedTabGroups.firstIndex(where: { $0.id == id }) else { return }
        let group = pinnedTabGroups[index]

        if let activeTabID, group.tabs.contains(where: { $0.id == activeTabID }), let firstRegularTab = tabs.first {
            switchTo(tab: firstRegularTab)
        }

        for tab in group.tabs {
            tab.webViewModel.exitPictureInPicture()
            cleanUpWebView(tab.webViewModel)
            tabSwitcher.removeTabSwitch(tab)
        }

        pinnedTabGroups.remove(at: index)
        saveTabs()
    }

    /// Drops groups with no tabs. Runs after a move, except during a drag,
    /// where it waits for mouse up so the group the tab left doesn't vanish under the cursor.
    func removeEmptyPinnedTabGroups() {
        guard pinnedTabGroups.contains(where: \.tabs.isEmpty) else { return }
        pinnedTabGroups.removeAll { $0.tabs.isEmpty }
        saveTabs()
    }
}

// MARK: - MCP
extension TabManager {
    private struct MCPPageError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }
    private struct MCPActionError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    public func closeRegularTabMCP(_ id: String) throws {
        if tabs.count == 1 {
            throw MCPActionError(message: "Cant close tab when theres only 1 remaining")
        }
        guard let tab = self.tabs.first(where: { $0.id.uuidString == id }) else {
            throw MCPActionError(message: "No regular tab found with the id provided")
        }
        closeTab(tab: tab)
    }

    public func runJavascript(tabID: String, javascript: String) async throws -> String? {
        isMCPCallActive = true
        defer { isMCPCallActive = false }

        let webView = try webView(forID: tabID)

        func formatJavascript(for result: Any?) -> String {
                guard let result else {
                    return "No result"
                }

                if result is NSNull {
                    return "null"
                }

                if let data = try? JSONSerialization.data(
                    withJSONObject: result,
                    options: [.prettyPrinted, .fragmentsAllowed, .sortedKeys]
                ),
                   let string = String(data: data, encoding: .utf8) {
                    return string
                }

                return String(describing: result)
        }

        do {
            let result = try await webView.evaluateJavaScript(
                javascript
            )
            return formatJavascript(for: result)
        } catch {
            throw error
        }
    }

    public func dropFilePathIntoInput(tabID: String, mcpId: String, filePath: String) async throws -> Bool {
        isMCPCallActive = true
        defer { isMCPCallActive = false }

        let webView = try webView(forID: tabID)

        let url: URL = URL(fileURLWithPath: filePath)
        let data = try Data(contentsOf: url)
        let base64 = data.base64EncodedString()
        let fileName = url.lastPathComponent
        let mimeType = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"

        do {
            let result = try await webView.callAsyncJavaScript(
                "return window.comfyDropFile(mcpId, base64, fileName, mimeType)",
                arguments: [
                    "mcpId": mcpId,
                    "base64": base64,
                    "fileName": fileName,
                    "mimeType": mimeType
                ],
                in: nil,
                contentWorld: .page
            )

            return result as? Bool ?? false
        } catch {
            throw error
        }
    }

    public func typeTextIntoInput(tabID: String, mcpId: String, text: String, clearFirst: Bool, pressEnter: Bool) async throws -> String? {
        isMCPCallActive = true
        defer { isMCPCallActive = false }

        let webView = try webView(forID: tabID)

        do {
            let result = try await webView.callAsyncJavaScript(
                "return window.comfyTypeIntoElement(mcpId, text, clearFirst, pressEnter) ",
                arguments: [
                    "mcpId": mcpId,
                    "text": text,
                    "clearFirst": clearFirst,
                    "pressEnter": pressEnter
                ],
                in: nil,
                contentWorld: .page
            )

            guard let result,
                  JSONSerialization.isValidJSONObject(result),
                  let data = try? JSONSerialization.data(withJSONObject: result),
                  let json = String(data: data, encoding: .utf8)
                    else {
                throw MCPPageError(message: "Invalid JavaScript result")
            }

            return json
        } catch {
            throw error
        }
    }

    public func scrollTab(tabID: String, direction: String, amount: Double) async throws -> String {
        isMCPCallActive = true
        defer { isMCPCallActive = false }

        let webView = try webView(forID: tabID)

        do {
            let result = try await webView.callAsyncJavaScript(
                "return window.comfyScrollTab(direction, amount)",
                arguments: [
                    "direction": direction,
                    "amount": amount
                ],
                in: nil,
                contentWorld: .page
            )

            guard let result,
                  JSONSerialization.isValidJSONObject(result),
                  let data = try? JSONSerialization.data(withJSONObject: result),
                  let json = String(data: data, encoding: .utf8)
                    else {
                throw MCPPageError(message: "Invalid scroll result")
            }

            return json
        } catch {
            throw error
        }
    }

    public func getElementsOnTab(tabID: String) async throws -> String? {
        isMCPCallActive = true
        defer { isMCPCallActive = false }

        let webView = try webView(forID: tabID)

        do {
            if let elements = try await webView.evaluateJavaScript(
                "window.comfyGetPageElements()"
            ) as? [[String: Any]] {
                let data = try JSONSerialization.data(
                    withJSONObject: elements,
                    options: [.prettyPrinted]
                )
                return String(decoding: data, as: UTF8.self)
            } else {
                throw MCPPageError(message: "Javascript Returned Wrong Format")
            }
        } catch {
            throw error
        }
    }

    public func clickElement(tabID: String, id: String) async -> Bool {
        isMCPCallActive = true
        defer { isMCPCallActive = false }

        guard let tabID = UUID(uuidString: tabID) else {
            return false
        }
        guard let tab = tab(forID: tabID) else {
            return false
        }
        guard let webView = tab.webViewModel.webView else {
            return false
        }

        do {
            let result = try await webView.callAsyncJavaScript(
                "return window.comfyClickElement(id)",
                arguments: ["id": "\(id)"],
                in: nil,
                contentWorld: .page
            )
            return result as? Bool ?? false
        } catch {
            return false
        }
    }

    public func focusTab(_ id: String) -> Bool {
        let id = UUID(uuidString: id)

        if let tab = self.tabs.first(where: { $0.id == id }) {
            self.switchTo(tab: tab)
            return true
        }
        if let tab = self.allPinnedTabs.first(where: { $0.id == id }) {
            self.switchTo(tab: tab)
            return true
        }
        return false
    }

    public func getScreenshotFor(tabID: String) async -> NSImage? {
        isMCPCallActive = true
        defer { isMCPCallActive = false }

        guard let tab = allTabs.first(where: { $0.id.uuidString == tabID }) else {
            return nil
        }
        return try? await tab.webView?.takeSnapshot(configuration: nil)
    }

    public func getDescription() -> [String] {
        var info: [String] = []
        for tab in self.tabs {
            info.append(
                """
                Title: \(tab.webViewModel.pageTitle)
                ID: \(tab.id)
                Current URL: \(tab.webViewModel.currentURL?.absoluteString ?? "NONE"),
                Page Title: \(tab.webViewModel.pageTitle)
                isFocused: \(activeTabID == tab.id)
                isLoadingCurrentUrl: \(tab.webViewModel.isLoading)
                isPinned: False
                isHibernated: False
                """
            )
        }
        for tab in self.allPinnedTabs {
            info.append(
                """
                Title: \(tab.webViewModel.pageTitle)
                ID: \(tab.id)
                Current URL: \(tab.webViewModel.currentURL?.absoluteString ?? "NONE")
                Page Title: \(tab.webViewModel.pageTitle)
                isFocused: \(activeTabID == tab.id)
                isLoadingCurrentUrl: \(tab.webViewModel.isLoading)
                isPinned: True
                isHibernated: \(tab.webViewModel.isHibernated ? "True" : "False")
                """
            )
        }

        return info
    }
}
