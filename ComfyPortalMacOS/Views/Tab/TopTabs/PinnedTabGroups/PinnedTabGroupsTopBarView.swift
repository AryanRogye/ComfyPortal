//
//  PinnedTabGroupsTopBarView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/2/26.
//

import AppKit
import SwiftUI

struct PinnedTabGroupsState {
    var groups: [PinnedTabGroup]
    var activeID: WebViewModel.ID?
    var iconColor: Color?
    var selectedTabBackgroundColor: Color
    let faviconService: FaviconService
    let onCloseTab: (any Tab) -> Void
    let onClick: (any Tab) -> Void
    let onHibernate: (any Tab) -> Void
    let onUnPinTab: (any Tab) -> Void
    let onToggleGroup: (UUID) -> Void
    let onMakeGroupMenu: (UUID) -> NSMenu?
    let onMakeGroupMenuItems: (any Tab) -> [NSMenuItem]
    let onDragLeft: (UUID, Int) -> Void
    let onDragRight: (UUID, Int) -> Void
    let onBeginDrag: (any Tab, NSEvent) -> Void
    let onHoverAreaForTab: (HoverTabInfo?) -> Void
}

/// Holds the pinned groups, between the pinned and regular tabs.
/// Each group is a chip, an expanded group's tabs follow its chip:
///
/// ```
/// [ (AI) (Dev) [o][o][o] (Work) ]
///             ^ Dev's tabs, reorderable among themselves
/// ```
///
/// Tab views are keyed by tab id across every group, so a tab dragged from one
/// group into another keeps its view.
final class PinnedTabGroupsTopBarView: NSView {

    var state: PinnedTabGroupsState {
        didSet { tabIDMovedToAnotherGroup = nil }
    }

    private var chipViews: [UUID: PinnedTabGroupChipView] = [:]
    private var tabViews: [UUID: PinnedTabContainer] = [:]
    private var underlineViews: [UUID: NSView] = [:]
    private var backgroundTabView: PinnedTabsBackgroundView?
    private var lastActiveID: WebViewModel.ID?
    private let hoverPanel: PinnedTabGroupHoverPanelController

    /// Where each group's tabs start, in bar coordinates, from the last layout
    private var tabsStartX: [UUID: CGFloat] = [:]
    /// The horizontal span each group owns for drops. Spans touch, so the
    /// whole bar is covered.
    private var groupSpans: [(groupID: UUID, minX: CGFloat, maxX: CGFloat)] = []

    private var draggingTabID: UUID?
    private var lastDragFrame: NSRect?
    private var dragGrabOffset: CGFloat = 0
    /// A tab dragged from one group into another stays in its old group in
    /// `state` until SwiftUI's next update. Until then drag calls for it are
    /// ignored, otherwise they would reorder the old group.
    private var tabIDMovedToAnotherGroup: UUID?

    init(state: PinnedTabGroupsState) {
        self.state = state
        self.hoverPanel = PinnedTabGroupHoverPanelController(
            faviconService: state.faviconService,
            onClick: state.onClick,
            onCloseTab: state.onCloseTab
        )
        super.init(frame: .zero)

        let background = PinnedTabsBackgroundView(selectedTabBackgroundColor: state.selectedTabBackgroundColor)
        addSubview(background)
        self.backgroundTabView = background

        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(
            width: PinnedTabGroupLayoutMath.totalWidth(for: state.groups),
            height: NSView.noIntrinsicMetric
        )
    }

    override func layout() {
        super.layout()
        updateGroups()
        hoverPanel.update(groups: state.groups, activeID: state.activeID)
    }

    override func viewWillMove(toSuperview newSuperview: NSView?) {
        if newSuperview == nil {
            tabViews.values.forEach { $0.cancelHover() }
            hoverPanel.close()
        }
        super.viewWillMove(toSuperview: newSuperview)
    }

    public func changeTabBackgroundIfNeeded() {
        backgroundTabView?.updateBackgroundColor(backgroundColor: state.selectedTabBackgroundColor)
    }

    func closeHoverPanel() {
        hoverPanel.close()
    }

    /// Highlights the chip a dragged tab would be dropped into, `nil` clears it
    func setDropTargetGroup(_ groupID: UUID?) {
        for (id, chip) in chipViews {
            chip.setDropTarget(id == groupID)
        }
    }
}

// MARK: - Layout
extension PinnedTabGroupsTopBarView {

    private func updateGroups() {
        let rowY = bounds.minY + (PinnedTabLayoutMath.verticalInset - PinnedTabLayoutMath.extraTopInset + PinnedTabLayoutMath.extraBottomInset)
        let rowHeight = max(0, bounds.height - PinnedTabLayoutMath.verticalInset * 2 - PinnedTabLayoutMath.extraBottomInset)
        let tabWidth = PinnedTabGroupLayoutMath.tabWidth
        let spacing = PinnedTabGroupLayoutMath.groupSpacing

        var x = bounds.minX + PinnedTabGroupLayoutMath.outerPadding
        var seenGroups = Set<UUID>()
        var seenTabs = Set<UUID>()
        var containsActiveTab = false
        var newTabsStartX: [UUID: CGFloat] = [:]
        var newGroupSpans: [(groupID: UUID, minX: CGFloat, maxX: CGFloat)] = []

        for (groupIndex, group) in state.groups.enumerated() {
            seenGroups.insert(group.id)
            let groupStartX = x

            /// the chip sits inset inside its slot so neighbors don't touch
            let chipWidth = PinnedTabGroupLayoutMath.chipWidth(forName: group.name)
            let chipFrame = NSRect(x: x, y: rowY, width: chipWidth, height: rowHeight)
                .insetBy(dx: 2, dy: PinnedTabGroupLayoutMath.chipVerticalInset)
            let groupContainsActiveTab = group.tabs.contains(where: { $0.id == state.activeID })

            if let chip = chipViews[group.id] {
                chip.frame = chipFrame
                chip.update(group: group, containsActiveTab: groupContainsActiveTab)
            } else {
                let chip = PinnedTabGroupChipView(
                    group: group,
                    containsActiveTab: groupContainsActiveTab,
                    onClick: { [weak self] groupID in
                        guard let self else { return }
                        self.hoverPanel.close()
                        self.state.onToggleGroup(groupID)
                    },
                    onHoverChanged: { [weak self] groupID, isInside in
                        guard let self, let chip = self.chipViews[groupID] else { return }
                        self.hoverPanel.chipHoverChanged(groupID: groupID, isInside: isInside, chip: chip)
                    },
                    onMakeMenu: { [weak self] groupID in
                        self?.hoverPanel.close()
                        return self?.state.onMakeGroupMenu(groupID)
                    }
                )
                chip.frame = chipFrame
                addSubview(chip)
                chipViews[group.id] = chip
            }
            x += chipWidth
            newTabsStartX[group.id] = x

            if group.isExpanded {
                let tabsStart = x
                for tab in group.tabs {
                    seenTabs.insert(tab.id)
                    let frame = NSRect(x: x, y: rowY, width: tabWidth, height: rowHeight)
                    x += tabWidth

                    if draggingTabID == tab.id {
                        if tab.id == state.activeID {
                            containsActiveTab = true
                            backgroundTabView?.clearActiveFrame()
                        }
                        continue
                    }

                    let isActive = tab.id == state.activeID
                    placeTabView(for: tab, in: group, frame: frame, isActive: isActive)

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
                placeUnderline(for: group, fromX: tabsStart, toX: x, rowY: rowY)
            } else {
                underlineViews[group.id]?.isHidden = true
            }

            /// spans meet halfway between groups, and the outer ones reach the bar's edges
            let isFirst = groupIndex == 0
            let isLast = groupIndex == state.groups.count - 1
            newGroupSpans.append((
                groupID: group.id,
                minX: isFirst ? bounds.minX : groupStartX - spacing / 2,
                maxX: isLast ? bounds.maxX : x + spacing / 2
            ))

            x += spacing
        }

        tabsStartX = newTabsStartX
        groupSpans = newGroupSpans

        if !containsActiveTab {
            backgroundTabView?.clearActiveFrame()
        }

        for id in chipViews.keys where !seenGroups.contains(id) {
            chipViews[id]?.removeFromSuperview()
            chipViews[id] = nil
            underlineViews[id]?.removeFromSuperview()
            underlineViews[id] = nil
        }
        for id in tabViews.keys where !seenTabs.contains(id) {
            tabViews[id]?.removeFromSuperview()
            tabViews[id] = nil
        }
    }

    private func placeTabView(for tab: PinnedTab, in group: PinnedTabGroup, frame: NSRect, isActive: Bool) {
        if let view = tabViews[tab.id] {
            view.frame = frame
            view.update(
                isActive: isActive,
                tabCount: group.tabs.count,
                iconColor: state.iconColor,
                selectedBackgroundColor: state.selectedTabBackgroundColor
            )
            return
        }

        let view = PinnedTabContainer(
            tab: tab,
            tabCount: group.tabs.count,
            isActive: isActive,
            iconColor: state.iconColor,
            selectedBackgroundColor: state.selectedTabBackgroundColor,
            faviconService: state.faviconService,
            onCloseTab: state.onCloseTab,
            onClick: state.onClick,
            onHover: { [weak self] hovering, frame in
                guard let self, let backgroundTabView = self.backgroundTabView else { return }
                if hovering {
                    backgroundTabView.setHoverFrame(backgroundTabView.convert(frame, from: self))
                } else {
                    backgroundTabView.clearHoverFrame()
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
                hoverPanel.close()
                state.onBeginDrag(tab, event)
            },
            onMakeGroupMenuItems: { [weak self] tab in
                self?.state.onMakeGroupMenuItems(tab) ?? []
            },
            frame: frame
        )
        addSubview(view)
        tabViews[tab.id] = view
    }

    /// A thin line in the group's color under its expanded tabs, so they read as one group
    private func placeUnderline(for group: PinnedTabGroup, fromX minX: CGFloat, toX maxX: CGFloat, rowY: CGFloat) {
        let frame = NSRect(x: minX + 6, y: rowY + 1, width: max(0, maxX - minX - 12), height: 2)
        let underline: NSView
        if let existing = underlineViews[group.id] {
            underline = existing
        } else {
            underline = NSView()
            underline.wantsLayer = true
            underline.layer?.cornerRadius = 1
            underline.layer?.zPosition = 5
            addSubview(underline)
            underlineViews[group.id] = underline
        }
        underline.isHidden = group.tabs.isEmpty
        underline.frame = frame
        underline.layer?.backgroundColor = NSColor(group.color.color).cgColor
    }
}

// MARK: - Dragging Inside A Group
extension PinnedTabGroupsTopBarView {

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

    /// Moves the tab and reorders it inside its own group. The tab can't
    /// leave its group's tab area here, `TopTabsDragController` moves it between groups.
    private func didDrag(_ tab: any Tab, in group: PinnedTabGroup, direction: DragDirection) {
        guard let view = tabViews[tab.id], let tabsStart = tabsStartX[group.id] else { return }
        view.isDragging(true, selectedTabBackgroundColor: state.selectedTabBackgroundColor)
        view.layer?.zPosition = 10

        if lastDragFrame == nil {
            lastDragFrame = view.frame
        }
        self.draggingTabID = tab.id

        let tabsEnd = tabsStart + CGFloat(group.tabs.count) * PinnedTabGroupLayoutMath.tabWidth
        backgroundTabView?.clearHoverFrame()

        switch direction {
        case .left(let amount):
            view.frame.origin.x = max(view.frame.origin.x - amount, tabsStart)

            guard let index = group.tabs.firstIndex(where: { $0.id == tab.id }), index > 0 else { return }
            if let leftView = tabViews[group.tabs[index - 1].id] {
                let thresholdX = leftView.frame.minX + leftView.frame.width * 0.75
                if view.frame.minX < thresholdX {
                    lastDragFrame = leftView.frame
                    state.onDragLeft(group.id, index)
                }
            }

        case .right(let amount):
            view.frame.origin.x = min(view.frame.origin.x + amount, tabsEnd - view.frame.width)

            guard let index = group.tabs.firstIndex(where: { $0.id == tab.id }),
                  index + 1 < group.tabs.count else { return }
            if let rightView = tabViews[group.tabs[index + 1].id] {
                let thresholdX = rightView.frame.minX + rightView.frame.width * 0.25
                if view.frame.maxX > thresholdX {
                    lastDragFrame = rightView.frame
                    state.onDragRight(group.id, index)
                }
            }
        }
    }
}

// MARK: - Drag Controller
extension PinnedTabGroupsTopBarView: TopTabsDraggableBar {

    /// Each group's span in window coordinates, left to right, for
    /// `TopTabsDragController` to decide where a dragged tab is.
    func groupSpansInWindow() -> [(groupID: UUID, isExpanded: Bool, minX: CGFloat, maxX: CGFloat)] {
        guard window != nil else { return [] }
        return groupSpans.compactMap { span in
            guard let group = state.groups.first(where: { $0.id == span.groupID }) else { return nil }
            let minX = convert(NSPoint(x: span.minX, y: 0), to: nil).x
            let maxX = convert(NSPoint(x: span.maxX, y: 0), to: nil).x
            return (groupID: span.groupID, isExpanded: group.isExpanded, minX: minX, maxX: maxX)
        }
    }

    func dragTab(withID id: UUID, cursorWindowX: CGFloat, sectionStartWindowX: CGFloat) {
        guard id != tabIDMovedToAnotherGroup,
              let group = state.groups.first(where: { $0.tabs.contains(where: { $0.id == id }) }),
              let tab = group.tabs.first(where: { $0.id == id }),
              let view = tabViews[id] else {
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
            didDrag(tab, in: group, direction: .left(-deltaX))
        } else if deltaX > 0 {
            didDrag(tab, in: group, direction: .right(deltaX))
        }
    }

    func endTabDrag(withID id: UUID) {
        guard let tab = state.groups.lazy.flatMap(\.tabs).first(where: { $0.id == id }) else { return }
        didStopDrag(tab)
    }

    /// The tab left its group mid drag. Its view may stay (moved into another
    /// group of this bar), so the drag look is reset too.
    func forgetTabDrag() {
        if let draggingTabID, let view = tabViews[draggingTabID] {
            view.isDragging(false, selectedTabBackgroundColor: state.selectedTabBackgroundColor)
            view.layer?.zPosition = 0
        }
        tabIDMovedToAnotherGroup = draggingTabID
        draggingTabID = nil
        lastDragFrame = nil
    }
}
