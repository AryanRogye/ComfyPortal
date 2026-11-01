//
//  TopTabBarView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/15/26.
//

import AppKit
import SwiftUI

struct TopBarState {
    var tabs: [any Tab]
    var activeID: WebViewModel.ID?
    var iconColor: Color?
    var selectedTabBackgroundColor: Color
    let faviconService: FaviconService
    let onCloseTab: (any Tab) -> Void
    let onClick: (any Tab) -> Void
    let onPinTab: (any Tab) -> Void
    let onFavoriteTab: (any Tab) -> Void
    let onDragLeft: (Int) -> Void
    let onDragRight: (Int) -> Void
    let onHoverAreaForTab: (HoverTabInfo?) -> Void
}

/// This is the view that holds the Tabs and the the background view
/// it mananges drawing the tabs and moving the background to the area where the tab is
final class RegularTabsTopBarView: NSView {

    var state: TopBarState
    var favoriteState: FavoritesContainerState

    private var tabViews: [UUID: RegularTabContainer] = [:]
    private let favoritesContainer: FavoritesContainerView
    private var backgroundTabView: RegularTabsBackgroundView?
    private var lastActiveID: WebViewModel.ID?

    private var draggingTabID: UUID?
    private var lastDragFrame: NSRect?

    init(
        topBarState: TopBarState,
        favoriteState: FavoritesContainerState
    ) {
        self.state = topBarState
        self.favoriteState = favoriteState
        favoritesContainer = .init(favoriteState: favoriteState)
        super.init(frame: .zero)

        /// background sets its frame as the entire TopTabBarView's frame, because it has to move left and
        /// right between it
        let background: RegularTabsBackgroundView = .init(
            selectedTabBackgroundColor: state.selectedTabBackgroundColor,
            frame: self.bounds
        )

        self.translatesAutoresizingMaskIntoConstraints = false
        addSubview(background)
        addSubview(favoritesContainer)

        setContentHuggingPriority(.defaultHigh, for: .horizontal)
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        self.backgroundTabView = background
    }

    /// Max Width
    override var intrinsicContentSize: NSSize {
        NSSize(
            width: RegularTabLayoutMath.determineWidthForRegularTabs(
                withCount: state.tabs.count
            ) + favoritesContainer.intrinsicContentSize.width + 6,
            height: NSView.noIntrinsicMetric
        )
    }

    override func layout() {
        super.layout()
        updateTabs()
    }

    override func viewWillMove(toSuperview newSuperview: NSView?) {
        if newSuperview == nil {
            tabViews.values.forEach {
                $0.cancelHover()
            }
        }
        super.viewWillMove(toSuperview: newSuperview)
    }

    public func changeTabBackgroundIfNeeded() {
        backgroundTabView?.updateBackgroundColor(backgroundColor: state.selectedTabBackgroundColor)
        favoritesContainer.backgroundView?.updateBackgroundColor(backgroundColor: favoriteState.selectedTabBackgroundColor)
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }
}

// MARK: - Update Tabs
extension RegularTabsTopBarView {
    /// Fits Tabs in its needed location
    private func updateTabs() {

        let favoritesWidth = favoritesContainer.intrinsicContentSize.width

        favoritesContainer.updateTabs(off: bounds, width: favoritesWidth)

        /// calculate widths of the count including the selected index
        /// this is because selectedIndex could be in the compact area
        /// and would need to show full width
        let widths = RegularTabLayoutMath.tabWidths(
            availableWidth: max(0, bounds.width - favoritesWidth - 6),
            tabCount: state.tabs.count,
            activeIndex: state.tabs.firstIndex(where: { $0.id == state.activeID })
        )

        /// x starts at the left side
        var x = favoritesContainer.frame.maxX + 6

        /// seen helps us remove tabs that got removed
        var seen = Set<UUID>()

        /// Height of the tab
        let tabHeight = bounds.height - 5

        var containsActiveTab: Bool = false
        for (i, tab) in state.tabs.enumerated() {

            /// insert into the seen
            seen.insert(tab.id)

            /// create frame, pre determined by the widths array
            let frame = NSRect(
                x: x,
                y: bounds.minY,
                width: widths[i],
                height: tabHeight
            )

            /// x advances by the width
            x += widths[i]

            if draggingTabID == tab.id {
                if tab.id == state.activeID {
                    containsActiveTab = true

                    if let view = tabViews[tab.id] {
                        backgroundTabView?.setActiveFrame(
                            view.frame,
                            animated: false
                        )
                    }
                }
                continue
            }

            /// set isActive Flag
            let isActive = tab.id == state.activeID

            /// see if the tab[id] is in the map already, if it is
            /// we just update the ContainerTab
            if let containerTabView = tabViews[tab.id] {
                containerTabView.frame = frame
                containerTabView.update(isActive: isActive, tabCount: state.tabs.count, iconColor: state.iconColor)
            } else {
                /// this would mean this is our first time creating the ContainerTab
                let view = RegularTabContainer(
                    tab: tab,
                    tabCount: state.tabs.count,
                    isActive: isActive,
                    iconColor: state.iconColor,
                    faviconService: state.faviconService,
                    isDragging: false,
                    backgroundColor: state.selectedTabBackgroundColor,
                    onCloseTab: state.onCloseTab,
                    onClick: state.onClick,
                    onHover: { [weak self] hovering, frame in
                        guard let self else { return }
                        if hovering {
                            self.backgroundTabView?.setHoverFrame(frame)
                        } else {
                            self.backgroundTabView?.clearHoverFrame()
                        }
                    },
                    onHoverAreaForTab: state.onHoverAreaForTab,
                    onPinTab: { [weak self] tab in
                        guard let self else { return }
                        backgroundTabView?.clearHoverFrame()
                        state.onPinTab(tab)
                    },
                    onFavoriteTab: { [weak self] tab in
                        guard let self else { return }
                        backgroundTabView?.clearHoverFrame()
                        state.onFavoriteTab(tab)
                    },
                    onDrag: { [weak self] dragDirection in
                        guard let self else { return }
                        didDrag(tab, direction: dragDirection)
                    },
                    onDragStop: { [weak self] in
                        guard let self else { return }
                        didStopDrag(tab)
                    },
                    frame: frame
                )

                /// we add it to the heirchy
                addSubview(view)

                /// set it in its map
                tabViews[tab.id] = view
            }

            /// if this current index is active, we tell the backgroundTabView to move
            /// but only animate if it has not been set before
            if isActive {
                containsActiveTab = true
                backgroundTabView?.setActiveFrame(frame, animated: tab.id != lastActiveID)
                lastActiveID = tab.id
            }
        }

        if !containsActiveTab {
            backgroundTabView?.clearActiveFrame()
        }

        /// remove unseen views
        for id in tabViews.keys.filter({ !seen.contains($0) }) {
            tabViews[id]?.removeFromSuperview()
            tabViews[id] = nil
        }
    }

}

// MARK: - Dragging
extension RegularTabsTopBarView {
    private func didStopDrag(_ tab: any Tab) {
        guard let view = tabViews[tab.id] else { return }
        view.isDragging(false, selectedTabBackgroundColor: state.selectedTabBackgroundColor)
        if let lastDragFrame {
            view.frame = lastDragFrame
            backgroundTabView?.setActiveFrame(
                lastDragFrame,
                animated: false
            )
            self.lastDragFrame = nil
        }
        self.draggingTabID = nil
        view.layer?.zPosition = 0
        needsLayout = true
    }

    private func didDrag(_ tab: any Tab, direction: DragDirection) {
        guard let view = tabViews[tab.id] else { return }
        view.isDragging(true, selectedTabBackgroundColor: state.selectedTabBackgroundColor)
        view.layer?.zPosition = 10

        if lastDragFrame == nil {
            lastDragFrame = view.frame
        }
        self.draggingTabID = tab.id
        switch direction {
        case .left(let amount):
            if view.frame.origin.x - amount <= frame.minX {
                return
            }
            view.frame.origin.x -= amount
            self.backgroundTabView?.clearHoverFrame()


            /// see if we went left into the favorites area
            if view.frame.midX <= favoritesContainer.frame.maxX {
                /// right now we'll return this requires alot of advanced stuff
                return
            }


            guard let index = state.tabs.firstIndex(where: { $0.id == tab.id }),
                  index > 0
                    else { return }

            let leftTab = state.tabs[index - 1]

            if let leftView = tabViews[leftTab.id] {
                let thresholdX = leftView.frame.minX + leftView.frame.width * 0.75

                if view.frame.minX < thresholdX {
                    lastDragFrame = leftView.frame
                    state.onDragLeft(index)
                }
            }

        case .right(let amount):
            if view.frame.origin.x + amount >= frame.maxX {
                return
            }
            view.frame.origin.x += amount
            self.backgroundTabView?.clearHoverFrame()

            guard let index = state.tabs.firstIndex(where: { $0.id == tab.id }),
                  index + 1 < state.tabs.count
                    else { return }

            let rightTab = state.tabs[index + 1]

            if let rightView = tabViews[rightTab.id] {
                let thresholdX = rightView.frame.minX + rightView.frame.width * 0.25

                if view.frame.maxX > thresholdX {
                    lastDragFrame = rightView.frame
                    state.onDragRight(index)
                }
            }
        }
    }

}
