//
//  TopTabsDragController.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/28/26.
//

import AppKit
import SwiftUI

/// Owns a single tab drag in the top bar, from mouse down to mouse up.
///
/// The drag can't live inside the tab views, because moving a tab between the
/// pinned tabs, the pinned groups and the regular tabs destroys its container
/// view and creates a new one in the other bar. AppKit keeps sending
/// `mouseDragged` to the view that got the mouse down, so that gesture would
/// die with the old view.
///
/// Instead, a tab's `mouseDown` starts a session here. A local event monitor
/// follows the mouse until it is released and forwards each position to
/// whichever bar holds the tab at that moment.
///
/// The session tracks two things separately:
/// - the owner, the container that holds the tab right now
/// - the collapsed group the cursor is over, if any. Holding there expands the
///   group and moves the tab in, releasing there appends the tab to the group.
///
/// ```
///  [ pinned ][ (AI) (Dev) o o o (Work) ][ regular .......... ]
///   ^ zone      ^ hold   ^ zone Dev     ^ zone
///               2s to expand
/// ```
@MainActor
final class TopTabsDragController {

    /// What the cursor is over, as far as a drop is concerned
    private enum DropTarget: Equatable {
        /// a container the tab can live in: the pinned tabs, an expanded group or the regular tabs
        case location(TabLocation)
        /// a collapsed group's chip, the tab can't be placed inside it yet
        case collapsedGroup(UUID)
    }

    /// A horizontal span of the top bar, in window coordinates
    private struct DropZone {
        let target: DropTarget
        let minX: CGFloat
        let maxX: CGFloat

        func distance(to x: CGFloat) -> CGFloat {
            if x < minX { return minX - x }
            if x > maxX { return x - maxX }
            return 0
        }
    }

    private struct Session {
        let tabID: UUID
        /// The container that holds the tab right now
        var owner: TabLocation
        /// A collapsed group the cursor is over, separate from `owner`
        var hoveredCollapsedGroupID: UUID?
        var sectionStartWindowX: CGFloat
        var lastCursorWindowX: CGFloat
        weak var window: NSWindow?
    }

    /// How far past the edge of its own container the cursor has to go before a
    /// tab moves out. Large enough that reordering the first regular tab or the
    /// last pinned tab never moves it by accident.
    static let distancePastEdgeToSwitchSection: CGFloat = 10

    /// How long a dragged tab has to stay over a collapsed group to expand it
    static let holdOverCollapsedGroupToExpand: Duration = .seconds(2)

    weak var pinnedBar: PinnedTabsTopBarView?
    weak var groupsBar: PinnedTabGroupsTopBarView?
    weak var regularBar: RegularTabsTopBarView?
    weak var tabManager: TabManager?

    private var session: Session?
    private var eventMonitor: Any?
    private var expandGroupTask: Task<Void, Never>?

    /// Called from a tab's `mouseDown`
    public func beginDrag(tabID: UUID, in owner: TabLocation, with event: NSEvent) {
        /// stop drag because this means we started a new drag
        if session != nil {
            endDrag()
        }

        groupsBar?.closeHoverPanel()

        /// set the session
        session = Session(
            tabID: tabID,
            owner: owner,
            sectionStartWindowX: event.locationInWindow.x,
            lastCursorWindowX: event.locationInWindow.x,
            window: event.window
        )

        /// set the monitor
        eventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            guard let self else { return event }

            /// if we unclicked then we can stop the dragging
            /// and let the event go through
            if event.type == .leftMouseUp {
                self.endDrag()
                return event
            }

            /// this means that we're still dragging the tab
            /// so we can cancel all events that may be happening
            self.continueDrag(cursorWindowX: event.locationInWindow.x)
            return nil
        }
    }

    private func endDrag() {

        /// clear the event monitor
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
        }
        eventMonitor = nil
        expandGroupTask?.cancel()
        expandGroupTask = nil

        /// if a session exists then clear it
        guard let session else { return }
        self.session = nil
        groupsBar?.setDropTargetGroup(nil)

        /// released over a collapsed group: the tab goes to the end of it
        if let groupID = session.hoveredCollapsedGroupID,
           let tabManager,
           tabManager.moveTab(withID: session.tabID, to: .pinnedGroup(groupID), removingEmptyGroups: false) {
            bar(for: session.owner)?.forgetTabDrag()
            HapticManager.shared.strongHaptic()
        } else {
            /// stop the tab dragging
            bar(for: session.owner)?.endTabDrag(withID: session.tabID)
        }

        /// a group the tab left stayed through the drag, it goes now if it is empty
        tabManager?.removeEmptyPinnedTabGroups()

        if let window = session.window {
            window.isMovable = true
        }
    }
}

// MARK: - Following The Cursor
extension TopTabsDragController {

    private func continueDrag(cursorWindowX: CGFloat) {
        /// make sure a valid session exists
        guard var session else { return }

        /// set window is movable to false
        if let window = session.window, window.isMovable {
            window.isMovable = false
            AppLogging[.windowBehavior].log("[TopTabsDragController] Window Movable Set To \(window.isMovable)")
        }

        session.lastCursorWindowX = cursorWindowX
        self.session = session

        switch dropTarget(for: session, cursorWindowX: cursorWindowX) {
        case .location(let destination) where destination != session.owner:
            clearHoveredCollapsedGroup()
            moveDraggedTab(
                to: destination,
                at: insertionIndex(movingFrom: session.owner, into: .location(destination)),
                cursorWindowX: cursorWindowX
            )
        case .collapsedGroup(let groupID):
            hoverCollapsedGroup(groupID)
        default:
            clearHoveredCollapsedGroup()
        }

        followCursorInOwnerBar()
    }

    /// The new bar may not have a view for the tab yet, `TabManager`'s change
    /// reaches it on SwiftUI's next update. The bar ignores the call until
    /// then, and because positions are absolute nothing is lost meanwhile.
    private func followCursorInOwnerBar() {
        guard let session else { return }
        bar(for: session.owner)?.dragTab(
            withID: session.tabID,
            cursorWindowX: session.lastCursorWindowX,
            sectionStartWindowX: session.sectionStartWindowX
        )
    }

    /// Moves the tab in `TabManager` and hands the drag to the new owner's bar.
    /// Returns `false` when `TabManager` refuses, such as a split tab or a
    /// tab without a url, so the drag stays where it is.
    @discardableResult
    private func moveDraggedTab(to destination: TabLocation, at index: Int?, cursorWindowX: CGFloat) -> Bool {
        guard var session, let tabManager else { return false }

        /// groups the tab leaves stay until mouse up, so they don't vanish under the cursor
        guard tabManager.moveTab(
            withID: session.tabID,
            to: destination,
            at: index,
            removingEmptyGroups: false
        ) else {
            return false
        }

        /// The old bar would otherwise keep a stale `draggingTabID` around
        bar(for: session.owner)?.forgetTabDrag()
        session.owner = destination
        session.sectionStartWindowX = cursorWindowX
        self.session = session

        HapticManager.shared.strongHaptic()
        return true
    }
}

// MARK: - Collapsed Group Hover
extension TopTabsDragController {

    /// Starts the hold timer for a collapsed group. Hovering the same group
    /// again keeps the running timer.
    private func hoverCollapsedGroup(_ groupID: UUID) {
        guard var session, session.hoveredCollapsedGroupID != groupID else { return }

        expandGroupTask?.cancel()
        session.hoveredCollapsedGroupID = groupID
        self.session = session
        groupsBar?.setDropTargetGroup(groupID)

        expandGroupTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.holdOverCollapsedGroupToExpand)
            guard let self, !Task.isCancelled else { return }
            self.expandHoveredGroupAndMoveTabIn(groupID)
        }
    }

    /// The cursor left the collapsed group, cancel its timer
    private func clearHoveredCollapsedGroup() {
        expandGroupTask?.cancel()
        expandGroupTask = nil

        guard var session, session.hoveredCollapsedGroupID != nil else { return }
        session.hoveredCollapsedGroupID = nil
        self.session = session
        groupsBar?.setDropTargetGroup(nil)
    }

    /// The hold timer fired: expand the group and move the tab into it on the
    /// side the cursor came from.
    private func expandHoveredGroupAndMoveTabIn(_ groupID: UUID) {
        guard let session, session.hoveredCollapsedGroupID == groupID, let tabManager else { return }

        let index = insertionIndex(movingFrom: session.owner, into: .collapsedGroup(groupID))
        clearHoveredCollapsedGroup()

        withAnimation(.snappy(duration: 0.25)) {
            tabManager.expandPinnedTabGroup(withID: groupID)
        }
        HapticManager.shared.strongHaptic()
        moveDraggedTab(to: .pinnedGroup(groupID), at: index, cursorWindowX: session.lastCursorWindowX)

        /// the group's tab views appear on SwiftUI's next update,
        /// put the tab under the cursor then even if the mouse is still
        DispatchQueue.main.async { [weak self] in
            self?.followCursorInOwnerBar()
        }
    }
}

// MARK: - Drop Zones
extension TopTabsDragController {

    /// The zones of the whole top bar from left to right
    private func dropZones() -> [DropZone] {
        var zones: [DropZone] = []

        if let pinnedBar, pinnedBar.window != nil {
            let frame = pinnedBar.convert(pinnedBar.bounds, to: nil)
            zones.append(DropZone(target: .location(.pinned), minX: frame.minX, maxX: frame.maxX))
        }

        for span in groupsBar?.groupSpansInWindow() ?? [] {
            zones.append(DropZone(
                target: span.isExpanded ? .location(.pinnedGroup(span.groupID)) : .collapsedGroup(span.groupID),
                minX: span.minX,
                maxX: span.maxX
            ))
        }

        if let regularBar, regularBar.window != nil {
            let frame = regularBar.convert(regularBar.bounds, to: nil)
            zones.append(DropZone(target: .location(.regular), minX: frame.minX, maxX: frame.maxX))
        }

        return zones
    }

    /// `nil` while the cursor is within `distancePastEdgeToSwitchSection` of
    /// the owner's zone. Otherwise the zone under the cursor, or the nearest one
    /// when the cursor is in a gap or past the ends.
    ///
    /// ```
    /// [ pinned ][ regular .......... ]
    ///        ^ threshold for a regular tab, 10pt left of regular's edge
    /// ```
    private func dropTarget(for session: Session, cursorWindowX: CGFloat) -> DropTarget? {
        let zones = dropZones()
        let distance = Self.distancePastEdgeToSwitchSection

        if let ownerZone = zones.first(where: { $0.target == .location(session.owner) }),
           cursorWindowX >= ownerZone.minX - distance,
           cursorWindowX <= ownerZone.maxX + distance {
            return nil
        }

        return zones.min(by: { $0.distance(to: cursorWindowX) < $1.distance(to: cursorWindowX) })?.target
    }

    /// The tab lands on the side it came from: entering a container from the
    /// left puts it first, entering from the right puts it last (`nil` appends).
    ///
    /// Example: dragging a pinned tab right into the regular tabs gives `0`,
    /// dragging a regular tab left into the pinned tabs gives `nil`.
    private func insertionIndex(movingFrom owner: TabLocation, into target: DropTarget) -> Int? {
        let zones = dropZones()
        guard let ownerZone = zones.first(where: { $0.target == .location(owner) }),
              let targetZone = zones.first(where: { $0.target == target }) else {
            return nil
        }
        return targetZone.minX > ownerZone.minX ? 0 : nil
    }

    private func bar(for location: TabLocation) -> TopTabsDraggableBar? {
        switch location {
        case .pinned: return pinnedBar
        case .pinnedGroup: return groupsBar
        case .regular: return regularBar
        }
    }
}

/// What the controller needs from each bar
@MainActor
protocol TopTabsDraggableBar: AnyObject {
    /// Moves the dragged tab so it follows the cursor, and reorders it when it
    /// passes a neighbor. Does nothing if the bar has no view for the tab yet.
    func dragTab(withID id: UUID, cursorWindowX: CGFloat, sectionStartWindowX: CGFloat)

    /// Mouse up: snap the tab into its slot
    func endTabDrag(withID id: UUID)

    /// The tab left this bar mid drag, drop the drag state without snapping
    func forgetTabDrag()
}
