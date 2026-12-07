//
//  TopPinnedTabBarView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/19/26.
//

import SwiftUI
import AppKit

struct TopPinnedState {
    var pinnedTabs: [PinnedTab]
    var activeID: WebViewModel.ID?
    var iconColor: Color?
    var selectedTabBackgroundColor: Color
    let faviconService: FaviconService
    let onCloseTab: (any Tab) -> Void
    let onClick: (any Tab) -> Void
    let onHibernate: (any Tab) -> Void
    let onUnPinTab: (any Tab) -> Void
    let onDragLeft: (Int) -> Void
    let onDragRight: (Int) -> Void
    let onBeginDrag: (any Tab, NSEvent) -> Void
    let onHoverAreaForTab: (HoverTabInfo?) -> Void
    let onSplitTab: (any Tab) -> Void
    let onDuplicateTab: (any Tab) -> Void
    let onReturnToPinned: (any Tab) -> Void
}

final class PinnedTabsTopBarView: NSView {

    var state: TopPinnedState

    private var tabViews: [UUID: PinnedTabContainer] = [:]
    private var backgroundTabView: PinnedTabsBackgroundView?
    private var lastActiveID: WebViewModel.ID?

    private var draggingTabID: UUID?
    private var lastDragFrame: NSRect?
    private var dragGrabOffset: CGFloat = 0

    init(state: TopPinnedState) {
        self.state = state
        super.init(frame: .zero)

        let background = PinnedTabsBackgroundView(selectedTabBackgroundColor: state.selectedTabBackgroundColor)
        addSubview(background)

        self.backgroundTabView = background

        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    override var intrinsicContentSize: NSSize {
        let size = NSSize(
            width: PinnedTabLayoutMath.determineWidthForPinnedTabs(
                withCount: state.pinnedTabs.count
            ),
            height: NSView.noIntrinsicMetric
        )
        return size
    }

    override func layout() {
        super.layout()
        updateTabs()
    }

    public func changeTabBackgroundIfNeeded() {
        backgroundTabView?.updateBackgroundColor(backgroundColor: state.selectedTabBackgroundColor)
    }

    private func updateTabs() {
        let widths = PinnedTabLayoutMath.tabWidths(tabCount: state.pinnedTabs.count)

        /// x starts at the left side
        var x = bounds.minX

        var seen = Set<UUID>()

        // Match the tab frames to the inset background so the active and hover
        // highlights stay inside it.
        let tabVerticalInset = PinnedTabLayoutMath.verticalInset
        let extraTopInset = PinnedTabLayoutMath.extraTopInset
        let extraBottomInset = PinnedTabLayoutMath.extraBottomInset
        let tabHeight = max(0, bounds.height - tabVerticalInset * 2 - extraBottomInset)

        var containsActiveTab: Bool = false

        for (i, tab) in state.pinnedTabs.enumerated() {

            /// insert into the seen
            seen.insert(tab.id)

            /// create frame, pre determined by the widths array
            let frame = NSRect(
                x: x,
                y: bounds.minY + (tabVerticalInset - extraTopInset + extraBottomInset),
                width: widths[i],
                height: tabHeight
            )

            /// x advances by the width
            x += widths[i]

            if draggingTabID == tab.id {
                if tab.id == state.activeID {
                    containsActiveTab = true
                    /// this is different than the regular tabs, because its much smaller
                    backgroundTabView?.clearActiveFrame()
                }
                continue
            }

            /// set isActive Flag
            let isActive = tab.id == state.activeID

            if let containerTabView = tabViews[tab.id] {
                containerTabView.frame = frame
                containerTabView.update(
                    isActive: isActive,
                    tabCount: state.pinnedTabs.count,
                    iconColor: state.iconColor,
                    selectedBackgroundColor: state.selectedTabBackgroundColor
                )
            } else {
                /// this would mean this is our first time creating the ContainerTab
                let view = PinnedTabContainer(
                    tab: tab,
                    tabCount: state.pinnedTabs.count,
                    isActive: isActive,
                    iconColor: state.iconColor,
                    selectedBackgroundColor: state.selectedTabBackgroundColor,
                    faviconService: state.faviconService,
                    onCloseTab: state.onCloseTab,
                    onClick: state.onClick,
                    onHover: { [weak self] hovering, frame in
                        guard let self else { return }
                        if hovering {
                            if let backgroundTabView = self.backgroundTabView {
                                backgroundTabView.setHoverFrame(backgroundTabView.convert(frame, from: self))
                            }
                        } else {
                            self.backgroundTabView?.clearHoverFrame()
                        }
                    },
                    onHoverAreaForTab: state.onHoverAreaForTab,
                    onHibernate: { [weak self] tab in
                        guard let self else { return }
                        backgroundTabView?.clearHoverFrame()
                        state.onHibernate(tab)
                    },
                    onUnPinTab: { [weak self] tab in
                        guard let self else { return }
                        backgroundTabView?.clearHoverFrame()
                        state.onUnPinTab(tab)
                    },
                    onBeginDrag: { [weak self] event in
                        guard let self else { return }
                        state.onBeginDrag(tab, event)
                    },
                    onSplitTab: state.onSplitTab,
                    onDuplicateTab: state.onDuplicateTab,
                    onReturnToPinned: state.onReturnToPinned,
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
                if let backgroundTabView {
                    backgroundTabView.setActiveFrame(
                        backgroundTabView.convert(frame, from: self),
                        animated: tab.id != lastActiveID
                    )
                }
                lastActiveID = tab.id
            }
        }

        if !containsActiveTab {
            backgroundTabView?.clearActiveFrame()
        }

        for id in tabViews.keys.filter({ !seen.contains($0) }) {
            tabViews[id]?.removeFromSuperview()
            tabViews[id] = nil
        }
    }

    private func didStopDrag(_ tab: any Tab) {
        guard let view = tabViews[tab.id] else { return }
        view.isDragging(false, selectedTabBackgroundColor: state.selectedTabBackgroundColor)
        if let lastDragFrame {
            view.frame = lastDragFrame
            if let backgroundTabView {
                backgroundTabView.setActiveFrame(
                    backgroundTabView.convert(lastDragFrame, from: self),
                    animated: false
                )
            }
            self.lastDragFrame = nil
        }
        self.draggingTabID = nil
        view.layer?.zPosition = 0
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
            self.backgroundTabView?.clearHoverFrame()

            guard let index = state.pinnedTabs.firstIndex(where: { $0.id == tab.id }),
                  index > 0
                    else { return }

            let leftTab = state.pinnedTabs[index - 1]

            if let leftView = tabViews[leftTab.id] {
                let thresholdX = leftView.frame.minX + leftView.frame.width * 0.75

                if view.frame.minX < thresholdX {
                    lastDragFrame = leftView.frame
                    state.onDragLeft(index)
                }
            }

        case .right(let amount):
            view.frame.origin.x = min(
                view.frame.origin.x + amount,
                bounds.maxX - view.frame.width
            )
            self.backgroundTabView?.clearHoverFrame()

            guard let index = state.pinnedTabs.firstIndex(where: { $0.id == tab.id }),
                  index + 1 < state.pinnedTabs.count
                    else { return }

            let rightTab = state.pinnedTabs[index + 1]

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
extension PinnedTabsTopBarView: TopTabsDraggableBar {

    /// Places the tab under the cursor at the same spot it was grabbed, then
    /// lets `didDrag` reorder it.
    ///
    /// The first call of a drag works out the grab offset from `sectionStartWindowX`.
    /// For a tab that just came from the regular bar, that is where the cursor
    /// was when it crossed over, clamped onto the tab.
    func dragTab(withID id: UUID, cursorWindowX: CGFloat, sectionStartWindowX: CGFloat) {
        guard let tab = state.pinnedTabs.first(where: { $0.id == id }), let view = tabViews[id] else {
            return
        }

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
        guard let tab = state.pinnedTabs.first(where: { $0.id == id }) else { return }
        didStopDrag(tab)
    }

    func forgetTabDrag() {
        draggingTabID = nil
        lastDragFrame = nil
    }
}
