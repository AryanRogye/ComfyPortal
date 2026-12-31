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

    let profile: BrowserProfile

    private(set) var closedUrls: [ClosedTab] = []
    private let maxClosedUrls = 50

    private(set) var tabs: [RegularTab] = []
    private(set) var pinnedTabs: [PinnedTab] = []
    var tabsBeingWorkedOnInBackground: [WebViewModel] {
        allTabs.filter(\.isWorkingInBackground)
    }

    private(set) var activeTabID: WebViewModel.ID?

    private var lastAddedTab: Date? = nil

    private(set) var isMCPCallActive: Bool = false

    var activeRawTab: any Tab? {
        tabs.first(where: { $0.id == activeTab?.id }) ?? pinnedTabs.first(where: { $0.id == activeTab?.id })
    }

    /// The currently visible tab's view model.
    var activeTab: WebViewModel? {
        guard let activeTabID else { return nil }
        return allTabs.first { $0.id == activeTabID }
    }

    private let tabRestoration: TabRestoration
    public let tabExpiration = TabExpirationManager()

    var allTabs: [WebViewModel] {
        tabs.map(\.webViewModel) + pinnedTabs.map(\.webViewModel)
    }

    let tabSwitcher = TabSwitcher()

    let services: WebViewModelServices

    init(profile: BrowserProfile = .init(id: UUID(), name: "Default", isDefault: true)) {
        self.profile = profile
        self.tabRestoration = .init(profile: profile)
        self.services = WebViewModelServices(
            networkFilteringService: NetworkFilteringService(),
            popupFilteringService: PopupFilteringService(),
            searchCoordinator: SearchCoordinator(profileName: profile.name)
        )
        /// `TabManager` is created while `AppDelegate` initializes, before the run
        /// loop starts, so anything autoreleased here lands in the app's outermost
        /// pool, which never drains. WebKit/AppKit autorelease each new `WKWebView`,
        /// so without this pool the web views of tabs hibernated at launch never deinit.
        autoreleasepool {
            /// if we're ui testing dont restore
            if ProcessInfo.processInfo.environment["UI_TESTING"] != "1" {
                tabs = tabRestoration.restoreRegularTabs(services: services) ?? []
                pinnedTabs = tabRestoration.restorePinnedTabs(services: services) ?? []

                /// restoring tabs shouldnt count its search focused
                tabs.forEach { $0.webViewModel.isSearchFocused = false }
                pinnedTabs.forEach { $0.webViewModel.isSearchFocused = false }
            }


            if allTabs.isEmpty {
                addTab(switchTo: true)
            } else {
                activeTabID = tabRestoration.restoreActiveTabID(
                    pinnedTabs: pinnedTabs,
                    tabs: tabs,
                ) ?? allTabs.first?.id
                hibernateAllPinned()
                for tab in tabs {
                    if tab.id == activeTabID { continue }
                    tab.webViewModel.lastActiveAt = .now
                    tab.webViewModel.hibernate()
                    tab.webViewModel.loadFaviconWithoutOpening()
                }
                for tab in pinnedTabs {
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
            activeTabID: activeTab?.isPrivate == false ? activeTabID : nil
        )
    }

    func switchTo(vm: WebViewModel) {
        /// first we'll check pinned
        if let pinned = pinnedTabs.first(where: { $0.id == vm.id }) {
            switchTo(tab: pinned)
        }
        else if let regularTab = tabs.first(where: { $0.id == vm.id }) {
            switchTo(tab: regularTab)
        }
        else if let split = tabs.first(where: { $0.split?.webViewModel.id == vm.id }) {
            switchTo(tab: split)
        }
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

        /// If the tab we're leaving is in fullscreen, bring it back to normal first.
        /// We check both panes because a split can be fullscreen too.
        /// closeAllMediaPresentations would also close picture in picture, so we don't use it.
        let panes = [activeTab, (activeRawTab as? RegularTab)?.split?.webViewModel]
        for pane in panes {
            if let webView = pane?.webView, webView.fullscreenState != .notInFullscreen {
                webView.evaluateJavaScript("document.exitFullscreen(); 0")
            }
        }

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
            // The native New Tab page owns focus while it covers WebKit.
            if !destination.isShowingNewTabPage {
                if let regular = self?.activeRawTab as? RegularTab, regular.split != nil {
                    if !regular.isSplitFocused, !destination.isSearchFocused, let webView = destination.webView {
                        webView.window?.makeFirstResponder(webView)
                    }
                } else {
                    destination.webView?.focus()
                }
            }
            /// Grab Color
            destination.updateWebAppearance()
        }
    }

    /// Handles closing a tab when it contains two split panes.
    ///
    /// Only the currently focused pane is closed:
    /// - If the right (split) pane is focused, remove the split
    ///   and keep the original tab.
    /// - If the left (regular) pane is focused, clean up its web view
    ///   and promote the split pane to become the regular tab.
    ///
    /// - Parameter index: The index of the tab being closed.
    /// - Returns: `true` if a split existed and the close was handled,
    ///   or `false` if the tab should follow the normal close behavior.
    private func determineCloseForRegularTabIfSplitExists(index: Int) -> Bool {
        if let split = tabs[index].split {
            if tabs[index].isSplitFocused {
                unsplitTab(tabs[index])
            } else {
                /// this means that the regular tab needs to become the split
                let vm = split.webViewModel
                cleanUpWebView(tabs[index].webViewModel)
                tabs[index].webViewModel = vm
                tabs[index].split = nil
                self.activeTabID = vm.id
            }
            return true
        }
        return false
    }

    /// Function is called by `Command W` to close the tab
    func closeActiveTab() {
        guard let activeTabID else { return }
        guard let activeTab else { return }
        activeTab.exitPictureInPicture()
        if let pinned = pinnedTabs.first(where: { $0.id == activeTabID }) {
            /// this means that the tab is in the pinned tab
            /// we can hibernate the tab
            hibernate(pinned)
            return
        }

        guard let tab = tabs.first(where: { $0.id == activeTabID }) else { return }
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else {
            return
        }

        if determineCloseForRegularTabIfSplitExists(index: index) {
            return
        }

        if tabs.count == 1 { return }
        closeTab(tab: tab)
    }

    /// Function is called to close a tab
    /// will never show up on a pinned tab so we dont have to check this case
    func closeTab(tab: any Tab) {

        if pinnedTabs.contains(where: { $0.id == tab.id }) {
            /// this means that the tab is in the pinned tab
            /// we can hibernate the tab
            hibernate(tab)
            return
        }

        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else {
            return
        }

        /// Only if the selected tab is getting closed and it doesnt have a split do we move
        if let activeTab, tabs[index].split == nil {
            if activeTab.id == tabs[index].webViewModel.id {
                if tabs.indices.contains(index - 1) {
                    switchTo(tab: tabs[index - 1])
                } else if tabs.indices.contains(index + 1) {
                    switchTo(tab: tabs[index + 1])
                }
            }
        }


        if determineCloseForRegularTabIfSplitExists(index: index) {
            return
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
    /// Also used by the peek overlay when a peeked page is closed without becoming a tab.
    func cleanUpWebView(_ tab: WebViewModel) {
        if let webView = tab.webView {
            DeinitRegistry.shouldDeinit(webView)
        }
        DeinitRegistry.shouldDeinit(tab)

        /// Clear the DOM selection & active focus to dismiss any active Writing Tools session
        tab.webView?.evaluateJavaScript("window.getSelection()?.removeAllRanges(); document.activeElement?.blur();", completionHandler: nil)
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
        let vm = WebViewModel(isPrivate: false, services: services, profile: profile)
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
        withConfiguration configuration: WKWebViewConfiguration? = nil,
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

        let vm = WebViewModel(isPrivate: isPrivate, services: services, profile: profile, withConfiguration: configuration)

        let tab = RegularTab(vm: vm)
        tabs.append(tab)

        if switchTo {
            activateTab(tab)
        } else {
            /// Background views have no SwiftUI host to size them before WebKit lays out the page.
            let activeBounds = activeTab?.webView?.bounds ?? .zero
            let viewportSize = activeBounds.isEmpty ? CGSize(width: 1280, height: 800) : activeBounds.size
            vm.webView?.setFrameSize(viewportSize)
            vm.lastActiveAt = .now
        }

        if configuration == nil {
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
        }
        lastAddedTab = .now

        onTabCreated(tabs.first(where: { $0.webViewModel.id == vm.id }))
        return vm
    }

    func addTab(_ vm: WebViewModel) {
        let tab = RegularTab(vm: vm)
        tabs.append(tab)
        activateTab(tab)
    }

    /// Function handles inspecting the webview
    public func toggleWebInspector() {
        guard let activeRawTab else { return }
        if let regular = activeRawTab as? RegularTab {
            regular.toggleWebInspector()
        } else {
            activeRawTab.webViewModel.toggleWebInspector()
        }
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

            if let pinned = pinnedTabs.first(where: { $0.id == tab.id }) {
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
        return tab ?? pinnedTabs.first(where: { $0.id == id })
    }

    private func tab(forID id: UUID) -> (any Tab)? {
        let tab = tabs.first(where: { $0.id == id })
        return tab ?? pinnedTabs.first(where: { $0.id == id })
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

    /// Creates a split view using the currently active tab as the primary pane
    /// and the specified tab as the source of the secondary pane.
    ///
    /// The behavior depends on the type of the currently active tab:
    ///
    /// ## Regular Tabs
    /// - Splitting on itself opens the home page in the secondary pane.
    /// - Splitting with another regular or pinned tab loads that tab's
    ///   current URL in the secondary pane.
    /// - If the active tab already contains a split, no action is taken.
    ///
    /// ## Pinned Tabs
    /// Since pinned tabs cannot directly host split views, a new regular tab
    /// is created using the active pinned tab's current URL and becomes active.
    ///
    /// - Splitting on itself opens the home page in the secondary pane.
    /// - Splitting with another regular or pinned tab loads that tab's
    ///   current URL in the secondary pane.
    /// - The original pinned tab remains unchanged.
    ///
    /// Each secondary pane uses a new ``WebViewModel`` rather than transferring
    /// an existing web view. The selected tab remains unchanged.
    ///
    /// - Parameter tab: The tab whose current URL should be loaded in the
    ///   secondary pane. If it is the active tab itself or does not have a
    ///   current URL, the secondary pane loads the home page.
    ///
    /// - Note: Creating a regular tab from a pinned tab bypasses the
    ///   last-added-tab throttle.
    ///
    /// - Important: This operation is ignored if there is no active tab,
    ///   the active regular tab is already split, the active pinned tab
    ///   cannot be copied into a new regular tab, or a private source tab
    ///   would open in a public split.
    func splitTab(_ tab: any Tab) {

        guard let activeRawTab else { return }
        // Only regular tabs can host a private split.
        guard !tab.isPrivate || (activeRawTab as? RegularTab)?.isPrivate == true else { return }

        if let regularTab = activeRawTab as? RegularTab {

            /// quit early if the tab we're flipping on already does have a split
            guard regularTab.split == nil else { return }

            /// Grab the index so we can update it
            guard let index = tabs.firstIndex(where: { $0.id == regularTab.id }) else { return }

            let split = WebViewModel(isPrivate: regularTab.isPrivate, services: services, profile: profile)

            /// Called Split On Itself we create a new split
            if tab.id == regularTab.id {
                split.loadHome()
            }
            /// Called Split on another tab, pinned or regular, that has a page open.
            /// Copy its history when the web view is awake, otherwise just load its URL.
            else if let url = tab.webViewModel.currentURL {
                if let interactionState = tab.webViewModel.webView?.interactionState {
                    split.restoreHistory(interactionState, showing: url)
                } else {
                    split.loadURL(url)
                }
            }
            else {
                split.loadHome()
            }
            tabs[index].split = SplitTabState(webViewModel: split)

            return
        }
        if let pinnedTab = activeRawTab as? PinnedTab {

            guard let url = pinnedTab.webViewModel.currentURL else { return }

            guard let vm = addTab(switchTo: true, ignoreLastAddedTab: true, loadingUrl: url) else { return }
            guard let index = tabs.firstIndex(where: { $0.id == vm.id }) else { return }

            let split = WebViewModel(services: services, profile: profile)
            /// 3 Cases
            ///
            /// Split on Itself
            if tab.id == pinnedTab.id {
                split.loadHome()
            }
            /// Split on other tab, copying its history when the web view is awake
            else if let url = tab.webViewModel.currentURL {
                if let interactionState = tab.webViewModel.webView?.interactionState {
                    split.restoreHistory(interactionState, showing: url)
                } else {
                    split.loadURL(url)
                }
            }
            else {
                split.loadHome()
            }

            tabs[index].split = SplitTabState(webViewModel: split)

            return
        }
    }

    @discardableResult
    func splitTab(_ vm: WebViewModel) -> Bool {
        guard let activeRawTab else { return false }

        if let regularTab = activeRawTab as? RegularTab {

            /// quit early if the tab we're flipping on already does have a split
            guard regularTab.split == nil else { return false }

            /// Grab the index so we can update it
            guard let index = tabs.firstIndex(where: { $0.id == regularTab.id }) else { return false }

            let split = vm
            tabs[index].split = SplitTabState(webViewModel: split)
            return true
        }
        if let pinnedTab = activeRawTab as? PinnedTab {
            guard let pinnedURL = pinnedTab.webViewModel.currentURL else { return false }

            /// Pinned tabs can't hold a split, so open the pinned page as a new
            /// regular tab and put the peeked page beside it.
            /// Named `pinnedCopy` so it doesn't shadow the peeked `vm` parameter.
            guard let pinnedCopy = addTab(
                switchTo: true,
                ignoreLastAddedTab: true,
                loadingUrl: pinnedURL
            ) else { return false }

            guard let index = tabs.firstIndex(where: { $0.id == pinnedCopy.id }) else { return false }

            tabs[index].split = SplitTabState(webViewModel: vm)
            return true
        }
        return false
    }

    func splitTab(_ url: URL) {
        guard let activeRawTab else { return }

        if let regularTab = activeRawTab as? RegularTab {

            /// quit early if the tab we're flipping on already does have a split
            guard regularTab.split == nil else { return }

            /// Grab the index so we can update it
            guard let index = tabs.firstIndex(where: { $0.id == regularTab.id }) else { return }

            let split = WebViewModel(isPrivate: regularTab.isPrivate, services: services, profile: profile)

            split.loadURL(url)
            tabs[index].split = SplitTabState(webViewModel: split)
            return
        }
        if let pinnedTab = activeRawTab as? PinnedTab {
            guard let pinnedURL = pinnedTab.webViewModel.currentURL else { return }

            guard let vm = addTab(
                switchTo: true,
                ignoreLastAddedTab: true,
                loadingUrl: pinnedURL
            ) else { return }

            guard let index = tabs.firstIndex(where: { $0.id == vm.id }) else { return }

            let split = WebViewModel(services: services, profile: profile)
            split.loadURL(url)

            tabs[index].split = SplitTabState(webViewModel: split)
            return
        }
    }

    func unsplitTab(_ tab: any Tab) {
        /// make sure tab is a regular tab + a split tab already exists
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

        let tab = RegularTab(vm: .init(services: services, profile: profile))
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

        if let index = pinnedTabs.firstIndex(where: { $0.id == activeTabID }) {
            let newIndex = (index - 1 + pinnedTabs.count) % pinnedTabs.count
            switchTo(tab: pinnedTabs[newIndex])
        }
    }
    public func cycleTabRight() {
        guard let activeTabID else { return }
        if let index = tabs.firstIndex(where: { $0.id == activeTabID }) {
            let newIndex = (index + 1) % tabs.count
            switchTo(tab: tabs[newIndex])
            return
        }

        if let index = pinnedTabs.firstIndex(where: { $0.id == activeTabID }) {
            let newIndex = (index + 1) % pinnedTabs.count
            switchTo(tab: pinnedTabs[newIndex])
        }
    }

    func duplicateTab(_ tab: any Tab) {
        if let regularTab = tab as? RegularTab, let split = regularTab.split {
            guard let leftUrl = regularTab.webViewModel.currentURL else { return }
            guard let splitUrl = split.webViewModel.currentURL else { return }

            guard let vm = addTab(
                isPrivate: regularTab.isPrivate,
                switchTo: true,
                ignoreLastAddedTab: true,
                loadingUrl: leftUrl
            ) else { return }
            guard let index = tabs.firstIndex(where: { $0.id == vm.id }) else { return }

            let split = WebViewModel(
                isPrivate: regularTab.isPrivate,
                services: services,
                profile: profile
            )
            split.loadURL(splitUrl)

            tabs[index].split = SplitTabState(webViewModel: split)

        } else {
            guard let url = tab.webViewModel.currentURL else { return }

            addTab(
                isPrivate: tab.isPrivate,
                switchTo: true,
                ignoreLastAddedTab: true,
                loadingUrl: url
            )
        }
    }

    func returnToPinned(_ tab: any Tab) {
        guard let pinned = tab as? PinnedTab else { return }
        guard pinned.initialUrl != pinned.webViewModel.currentURL else { return }
        pinned.webViewModel.loadURL(pinned.initialUrl)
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
        guard let index = pinnedTabs.firstIndex(where: { $0.id == tab.id }) else {
            return
        }

        let vm = pinnedTabs[index].webViewModel

        if activeTabID == vm.id {
            if pinnedTabs.indices.contains(index - 1) && !pinnedTabs[index - 1].isHibernated {
                switchTo(tab: pinnedTabs[index - 1])
            } else if pinnedTabs.indices.contains(index + 1) && !pinnedTabs[index + 1].isHibernated {
                switchTo(tab: pinnedTabs[index + 1])
            } else if let firstRegularTab = tabs.first {
                switchTo(tab: firstRegularTab)
            } else {
                return
            }
        }

        vm.hibernate()
        tabSwitcher.removeTabSwitch(tab)
    }

    /// Function hanldes UnPinning a tab if the tab is marked as
    /// hibernated then we make sure to wake it before adding it back to the tabs
    ///
    /// - index: where the tab lands in `tabs`, `nil` appends it.
    ///   Dragging a pinned tab out passes `0` so it lands right next to the pinned area
    /// - returns: `true` if the tab moved
    @discardableResult
    func unPinTab(_ tab: any Tab, at insertionIndex: Int? = nil) -> Bool {
        guard let index = pinnedTabs.firstIndex(where: { $0.id == tab.id }) else { return false }

        let vm = tab.webViewModel

        if vm.isHibernated {
            if let pinnedTab = tab as? PinnedTab {
                vm.wake(initialUrl: pinnedTab.initialUrl)
            }
        }
        vm.lastActiveAt = .now

        let regular = pinnedTabs.removeAndGetRegular(at: index)
        tabs.insert(regular, at: min(insertionIndex ?? tabs.count, tabs.count))
        saveTabs()
        return true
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
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return false }
        guard tabs[index].split == nil else { return false }
        guard let pinned = tabs.removeAndGetPinned(at: index) else { return false }

        pinnedTabs.insert(pinned, at: min(insertionIndex ?? pinnedTabs.count, pinnedTabs.count))
        if tabs.count == 0 {
            self.addTab(switchTo: false, ignoreLastAddedTab: ignoreLastAddedTab)
        }
        saveTabs()
        return true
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


    public func beginBackgroundTabWork(tabID: String) throws {
        guard let tab = try tab(forID: tabID) else { return }
        tab.webViewModel.isWorkingInBackground = true
        tab.webViewModel.webView?.setPageActive(true)
    }

    public func endBackgroundTabWork(tabID: String) throws {
        guard let tab = try tab(forID: tabID) else { return }
        tab.webViewModel.isWorkingInBackground = false
        tab.webViewModel.webView?.setPageActive(false)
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

    public func getConsoleLogs(tabID: String) throws -> [String] {
        guard let tabID = UUID(uuidString: tabID) else {
            throw MCPPageError(message: "Cant Construct UUID")
        }
        guard let tab = tab(forID: tabID) else {
            throw MCPPageError(message: "Tab For This ID Does Not Exist")
        }
        return tab.webViewModel.consoleMessages
    }

    public func getNetworkRequests(tabID: String) throws -> [WebViewModel.NetworkRequestEntry] {
        guard let tabID = UUID(uuidString: tabID) else {
            throw MCPPageError(message: "Cant Construct UUID")
        }
        guard let tab = tab(forID: tabID) else {
            throw MCPPageError(message: "Tab For This ID Does Not Exist")
        }
        return tab.webViewModel.networkRequests
    }

    public func wakeTabFromHibernation(tabID: String) throws {
        guard let tabID = UUID(uuidString: tabID) else {
            throw MCPPageError(message: "Cant Construct UUID")
        }
        guard let tab = tab(forID: tabID) else {
            throw MCPPageError(message: "Tab For This ID Does Not Exist")
        }
        if let pinned = tab as? PinnedTab {
            pinned.webViewModel.wake(initialUrl: pinned.initialUrl)
        } else {
            tab.webViewModel.wake()
        }
    }

    public func typeIntoConsole(tabID: String, javascript: String) async throws -> Bool {
        guard let tabID = UUID(uuidString: tabID) else {
            throw MCPPageError(message: "Cant Construct UUID")
        }
        guard let tab = tab(forID: tabID) else {
            throw MCPPageError(message: "Tab For This ID Does Not Exist")
        }
        await tab.webViewModel.runInInspectorConsole(javascript)
        return true
    }

    public func clickElement(tabID: String, id: String) async throws -> Bool {
        isMCPCallActive = true
        defer { isMCPCallActive = false }

        guard let tabID = UUID(uuidString: tabID) else {
            throw MCPPageError(message: "Cant Construct UUID")
        }
        guard let tab = tab(forID: tabID) else {
            throw MCPPageError(message: "Tab For This ID Does Not Exist")
        }
        guard let webView = tab.webViewModel.webView else {
            throw MCPPageError(message: "A WebView For This Tab Does Not Exist")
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
        if let tab = self.pinnedTabs.first(where: { $0.id == id }) {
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
                isWorkingInBackground: \(tab.webViewModel.isWorkingInBackground)
                isPinned: False
                isHibernated: \(tab.webViewModel.isHibernated ? "True" : "False")
                """
            )
        }
        for tab in self.pinnedTabs {
            info.append(
                """
                Title: \(tab.webViewModel.pageTitle)
                ID: \(tab.id)
                Current URL: \(tab.webViewModel.currentURL?.absoluteString ?? "NONE")
                Page Title: \(tab.webViewModel.pageTitle)
                isFocused: \(activeTabID == tab.id)
                isLoadingCurrentUrl: \(tab.webViewModel.isLoading)
                isWorkingInBackground: \(tab.webViewModel.isWorkingInBackground)
                isPinned: True
                isHibernated: \(tab.webViewModel.isHibernated ? "True" : "False")
                """
            )
        }

        return info
    }
}
