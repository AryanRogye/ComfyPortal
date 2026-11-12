//
//  TabSwitcher.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/23/26.
//

// TODO: Move To Folder inside of Tabs/
import Foundation
import AppKit

@Observable
@MainActor
final class TabSwitcher {

    private(set) var tabsSwitchedTo: [TabSwitch] = []
    var isTabSwitcherShown: Bool = false
    var tabSwitcherIndex: Int = 0

    /// Class allows us to modify the image container and the view will reflect it
    @Observable
    @MainActor
    class TabSwitch: Identifiable, Equatable {
        static func == (lhs: borrowing TabSwitcher.TabSwitch, rhs: borrowing TabSwitcher.TabSwitch) -> Bool {
            lhs.id == rhs.id
        }
        
        enum `Type` {
            case regular
            case pinned
        }

        struct ImageContainer: Hashable {
            var image: NSImage?
            var lastTaken: Date?

            init() {
                self.image = nil
                self.lastTaken = nil
            }

            init(image: NSImage? = nil, lastTaken: Date = .now) {
                self.image = image
                self.lastTaken = lastTaken
            }
        }

        var id: WebViewModel.ID
        var image: ImageContainer
        var type: `Type`

        init(id: WebViewModel.ID, image: ImageContainer, type: Type) {
            self.id = id
            self.image = image
            self.type = type
        }
    }

    public func removeTabSwitch(_ tab: any Tab) {
        /// see if the tab removed is either selected, before selected, or after the selected
        let removeIndex = tabsSwitchedTo.firstIndex(where: { $0.id == tab.id })

        if tabSwitcherIndex == removeIndex {
            /// Selected tab is being removed
            /// Keep the same index to select the next tab
        }
        if let removeIndex {
            if removeIndex > tabSwitcherIndex {
                /// Removed tab was AFTER selected
                /// No index adjustment needed
            }
            if removeIndex < tabSwitcherIndex {
                tabSwitcherIndex -= 1
            }
        }

        tabsSwitchedTo.removeAll(where: { $0.id == tab.id })

        if tabsSwitchedTo.isEmpty {
            tabSwitcherIndex = 0
        } else {
            tabSwitcherIndex = min(tabSwitcherIndex, tabsSwitchedTo.count - 1)
        }
    }

    public func nextTabSwitcher(isFirst: Bool = false) {
        guard !tabsSwitchedTo.isEmpty else { return }

        if isFirst {
            tabSwitcherIndex = 0
        }

        tabSwitcherIndex = (tabSwitcherIndex + 1) % tabsSwitchedTo.count
    }

    public func previousTabSwitcher() {
        guard !tabsSwitchedTo.isEmpty else { return }

        tabSwitcherIndex = (tabSwitcherIndex - 1 + tabsSwitchedTo.count) % tabsSwitchedTo.count
    }
}

// MARK: - Store
extension TabSwitcher {

    static let maxAmount = 10

    /// Function is called when we're storing a tab into the TabSwitcher
    /// adds the tab into the first index
    public func storeTabSwitch(_ tab: any Tab) {

        tabsSwitchedTo.removeAll(where: { $0.id == tab.id })

        /// internally this is async so we will just call it and when we show it, we'll set the values

        if tab as? PinnedTab != nil {
            tabsSwitchedTo.insert(
                .init(
                    id: tab.id,
                    image: .init(),
                    type: .pinned
                ),
                at: 0
            )
        }
        if tab as? RegularTab != nil {
            tabsSwitchedTo.insert(
                .init(
                    id: tab.id,
                    image: .init(),
                    type: .regular
                ),
                at: 0
            )
        }

        /// Only keep max of these counts
        if tabsSwitchedTo.count > Self.maxAmount {
            tabsSwitchedTo.removeLast(tabsSwitchedTo.count - Self.maxAmount)
        }

        nextTabSwitcher()
    }
}

// MARK: - Load Tab Image
extension TabSwitcher {

    /// Loads Tab Images on launch of the `TabSwitcher`
    public func loadTabSwitchImageIfNeeded(
        regularTabs: [RegularTab],
        pinnedTabs: [PinnedTab],
        activeRawTab: any Tab?,
        completionHandler: @escaping () -> Void
    ) {
        let group = DispatchGroup()

        /// Loops all tabs
        for i in 0..<tabsSwitchedTo.count {
            let tab = tabsSwitchedTo[i]

            /// handle pinned tabs
            if let pinned = pinnedTabs.first(where: { $0.id == tab.id }) {
                if let index = self.tabsSwitchedTo.firstIndex(where: { $0.id == tab.id }) {
                    if pinned.id != activeRawTab?.id {
                        guard self.tabsSwitchedTo[index].image.image == nil else { continue }
                    }
                    group.enter()

                    pinned.webViewModel.loadImage { [weak self] image in
                        defer { group.leave() }
                        guard let self else { return }
                        self.tabsSwitchedTo[index].image = .init(image: image, lastTaken: .now)
                    }
                }
            }

            /// handle regular tabs
            if let regular = regularTabs.first(where: { $0.id == tab.id }) {
                if let index = self.tabsSwitchedTo.firstIndex(where: { $0.id == tab.id }) {
                    if regular.id != activeRawTab?.id {
                        guard self.tabsSwitchedTo[index].image.image == nil else { continue }
                    }
                    group.enter()

                    regular.webViewModel.loadImage{ [weak self] image in
                        defer { group.leave() }
                        guard let self else { return }

                        self.tabsSwitchedTo[index].image = .init(image: image, lastTaken: .now)
                    }
                }
            }
        }

        group.notify(queue: .main) {
            completionHandler()
        }
    }
}
