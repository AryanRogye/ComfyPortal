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
    var isInactiveTabBackgroundVisible: Bool
    let onCloseTab: (any Tab) -> Void
    let onClick: (any Tab) -> Void
    let onPinTab: (any Tab) -> Void
    let onSplitTab: (any Tab) -> Void
    let onDragLeft: (Int) -> Void
    let onDragRight: (Int) -> Void
    /// mouse down on a tab, hands the drag to `TopTabsDragController`
    let onBeginDrag: (any Tab, NSEvent) -> Void
    let onHoverAreaForTab: (HoverTabInfo?) -> Void
}

/// This is the view that holds the Tabs and the the background view
/// it mananges drawing the tabs and moving the background to the area where the tab is
final class RegularTabsTopBarView: NSView {

    var state: TopBarState

    private var tabViews: [UUID: RegularTabContainer] = [:]
    private var backgroundTabView: RegularTabsBackgroundView?
    private var hoverBackgroundTabView: RegularTabsHoverBackgroundView?
    private var regularTabsInactiveBackgroundView: RegularTabsInactiveBackgroundView?
    private var lastActiveID: WebViewModel.ID?

    private var draggingTabID: UUID?
    private var lastDragFrame: NSRect?
    /// distance from the dragged tab's leading edge to the cursor, so the tab
    /// doesn't jump to put its edge under the cursor
    private var dragGrabOffset: CGFloat = 0

    init(
        topBarState: TopBarState
    ) {
        self.state = topBarState
        super.init(frame: .zero)

        /// background sets its frame as the entire TopTabBarView's frame, because it has to move left and
        /// right between it
        let background: RegularTabsBackgroundView = .init(
            selectedTabBackgroundColor: state.selectedTabBackgroundColor,
            frame: self.bounds
        )
        let hoverBackground = RegularTabsHoverBackgroundView(
            frame: self.bounds
        )
        let inactiveBackground = RegularTabsInactiveBackgroundView(
            frame: self.bounds
        )

        self.translatesAutoresizingMaskIntoConstraints = false
        addSubview(background)
        addSubview(hoverBackground)
        addSubview(inactiveBackground)

        setContentHuggingPriority(.defaultHigh, for: .horizontal)
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        self.backgroundTabView = background
        self.hoverBackgroundTabView = hoverBackground
        self.regularTabsInactiveBackgroundView = inactiveBackground

        backgroundTabView?.layer?.zPosition = 2
        hoverBackgroundTabView?.layer?.zPosition = 1
        regularTabsInactiveBackgroundView?.layer?.zPosition = 2
    }

    override var intrinsicContentSize: NSSize {
        NSSize(
            width: RegularTabLayoutMath.determineWidthForRegularTabs(
                withCount: state.tabs.count
            ),
            height: NSView.noIntrinsicMetric
        )
    }

    override func layout() {
        super.layout()
        updateTabs()
    }

    override func viewWillMove(toSuperview newSuperview: NSView?) {
        if newSuperview == nil {
            tabViews.values.forEach { $0.cancelHover() }
        }
        super.viewWillMove(toSuperview: newSuperview)
    }

    public func changeTabBackgroundIfNeeded() {
        backgroundTabView?.updateBackgroundColor(backgroundColor: state.selectedTabBackgroundColor)
    }

    /// Fits Tabs in its needed location
    private func updateTabs() {

        self.regularTabsInactiveBackgroundView?.isHidden = !state.isInactiveTabBackgroundVisible

        /// calculate widths of the count including the selected index
        /// this is because selectedIndex could be in the compact area
        /// and would need to show full width
        let widths = RegularTabLayoutMath.tabWidths(
            availableWidth: bounds.width,
            tabCount: state.tabs.count,
            activeIndex: state.tabs.firstIndex(where: { $0.id == state.activeID })
        )

        /// x starts at the left side
        var x = bounds.minX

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
                containerTabView.update(tab: tab, isActive: isActive, tabCount: state.tabs.count, iconColor: state.iconColor, selectedBackgroundColor: state.selectedTabBackgroundColor)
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
                    onClick: { [weak self] tab in
                        guard let self else { return }
                        self.regularTabsInactiveBackgroundView?.removeFrame(for: tab.id)
                        self.hoverBackgroundTabView?.clearHoverFrame()
                        state.onClick(tab)
                    },
                    onHover: { [weak self] hovering, frame in
                        guard let self else { return }
                        if hovering {
                            if state.activeID != tab.id {
                                self.hoverBackgroundTabView?.setHoverFrame(self.inactiveBackgroundFrame(frame, for: tab.id))
                            } else {
                                self.hoverBackgroundTabView?.clearHoverFrame()
                            }
                        } else {
                            self.hoverBackgroundTabView?.clearHoverFrame()
                        }
                    },
                    onHoverAreaForTab: state.onHoverAreaForTab,
                    onPinTab: { [weak self] tab in
                        guard let self else { return }
                        self.hoverBackgroundTabView?.clearHoverFrame()
                        state.onPinTab(tab)
                    },
                    onSplitTab: state.onSplitTab,
                    onBeginDrag: { [weak self] event in
                        guard let self else { return }
                        state.onBeginDrag(tab, event)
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
                regularTabsInactiveBackgroundView?.removeFrame(for: tab.id)
                lastActiveID = tab.id
            } else {
                regularTabsInactiveBackgroundView?.addFrame(inactiveBackgroundFrame(frame, for: tab.id), withID: tab.id)
            }
        }

        if !containsActiveTab {
            backgroundTabView?.clearActiveFrame()
        }

        /// remove unseen views
        for id in tabViews.keys.filter({ !seen.contains($0) }) {
            regularTabsInactiveBackgroundView?.removeFrame(for: id)
            tabViews[id]?.removeFromSuperview()
            tabViews[id] = nil
        }
    }

    private func inactiveBackgroundFrame(_ frame: NSRect, for id: UUID) -> NSRect {
        guard let index = state.tabs.firstIndex(where: { $0.id == id }) else { return frame }
        let leftInset: CGFloat = index > 0 && state.tabs[index - 1].id != state.activeID ? 2 : 0
        let rightInset: CGFloat = index + 1 < state.tabs.count && state.tabs[index + 1].id != state.activeID ? 2 : 0
        return NSRect(x: frame.minX - leftInset, y: frame.minY,
                      width: frame.width + leftInset + rightInset, height: frame.height)
    }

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
        view.layer?.zPosition = view.zPosition
        layout()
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
            view.frame.origin.x = max(view.frame.origin.x - amount, bounds.minX)
            self.hoverBackgroundTabView?.clearHoverFrame()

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
            view.frame.origin.x = min(view.frame.origin.x + amount, bounds.maxX - view.frame.width)
            self.hoverBackgroundTabView?.clearHoverFrame()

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

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }
}

// MARK: - Drag Controller
extension RegularTabsTopBarView: TopTabsDraggableBar {

    /// Places the tab under the cursor at the same spot it was grabbed, then
    /// lets `didDrag` reorder it.
    ///
    /// The first call of a drag works out the grab offset from `sectionStartWindowX`.
    /// For a tab that just came from the pinned bar, that is where the cursor
    /// was when it crossed over, clamped onto the tab.
    func dragTab(withID id: UUID, cursorWindowX: CGFloat, sectionStartWindowX: CGFloat) {
        guard let tab = state.tabs.first(where: { $0.id == id }),
              let view = tabViews[id]
        else { return }

        if draggingTabID != id {
            let startX = convert(NSPoint(x: sectionStartWindowX, y: 0), from: nil).x
            dragGrabOffset = min(max(startX - view.frame.minX, 0), view.frame.width)
        }

        let cursorX = convert(NSPoint(x: cursorWindowX, y: 0), from: nil).x
        let deltaX = (cursorX - dragGrabOffset) - view.frame.minX

        view.cancelHover()

        if deltaX < 0 {
            didDrag(tab, direction: .left(-deltaX))
        } else if deltaX > 0 {
            didDrag(tab, direction: .right(deltaX))
        }
    }

    func endTabDrag(withID id: UUID) {
        guard let tab = state.tabs.first(where: { $0.id == id }) else { return }
        didStopDrag(tab)
    }

    func forgetTabDrag() {
        draggingTabID = nil
        lastDragFrame = nil
    }
}
