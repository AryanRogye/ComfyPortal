//
//  TopTabsDragController.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/28/26.
//

import AppKit

/// Owns a single tab drag in the top bar, from mouse down to mouse up.
///
/// The drag can't live inside the tab views, because moving a tab between the
/// pinned and regular bars destroys its container view and creates a new one in
/// the other bar. AppKit keeps sending `mouseDragged` to the view that got the
/// mouse down, so that gesture would die with the old view.
///
/// Instead, a tab's `mouseDown` starts a session here. A local event monitor
/// follows the mouse until it is released and forwards each position to
/// whichever bar holds the tab at that moment.
///
/// ```
///  [ pinned ][ regular .......... ]
///            ^ cursor 40pt left of here -> pin it (append to pinned)
///          ^ cursor 40pt right of here  -> unpin it (insert at regular 0)
/// ```
@MainActor
final class TopTabsDragController {

    enum Section {
        case pinned
        case regular
    }

    private struct Session {
        let tabID: UUID
        var section: Section
        var sectionStartWindowX: CGFloat
        weak var window: NSWindow?
    }

    /// How far past the edge of its own bar the cursor has to go before a tab
    /// moves to the other bar. Large enough that reordering the first regular
    /// tab or the last pinned tab never moves it by accident.
    static let distancePastEdgeToSwitchSection: CGFloat = 10

    weak var pinnedBar: PinnedTabsTopBarView?
    weak var regularBar: RegularTabsTopBarView?
    weak var tabManager: TabManager?

    private var session: Session?
    private var eventMonitor: Any?

    /// Called from a tab's `mouseDown`
    public func beginDrag(tabID: UUID, in section: Section, with event: NSEvent) {
        /// stop drag because this means we started a new drag
        if session != nil {
            endDrag()
        }

        /// set the session
        session = Session(
            tabID: tabID,
            section: section,
            sectionStartWindowX: event.locationInWindow.x,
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
            self.continueDrag(with: event)
            return nil
        }
    }

    private func endDrag() {

        /// clear the event monitor
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
        }
        eventMonitor = nil

        /// if a session exists then clear it
        guard let session else { return }
        self.session = nil

        /// stop the tab dragging
        let sectionView = bar(for: session.section)
        sectionView?.endTabDrag(withID: session.tabID)

        if let window = session.window {
            window.isMovable = true
        }
    }
}

extension TopTabsDragController {

    private func continueDrag(with event: NSEvent) {
        /// make sure a valid session exists
        guard var session else { return }

        /// set window is movable to false
        if let window = session.window, window.isMovable {
            window.isMovable = false
            AppLogging[.windowBehavior].log("[TopTabsDragController] Window Movable Set To \(window.isMovable)")
        }

        let cursorWindowX = event.locationInWindow.x

        if let newSection = sectionToMoveIntoIfDraggedFarEnough(session, cursorWindowX: cursorWindowX),
           moveTab(session.tabID, from: session.section, to: newSection) {
            /// The old bar would otherwise keep a stale `draggingTabID` around
            bar(for: session.section)?.forgetTabDrag()
            session.section = newSection
            session.sectionStartWindowX = cursorWindowX
            self.session = session

            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }

        /// The new bar may not have a view for the tab yet, `TabManager`'s change
        /// reaches it on SwiftUI's next update. The bar ignores the call until
        /// then, and because positions are absolute nothing is lost meanwhile.
        bar(for: session.section)?.dragTab(
            withID: session.tabID,
            cursorWindowX: cursorWindowX,
            sectionStartWindowX: session.sectionStartWindowX
        )
    }
}

extension TopTabsDragController {
    private func sectionToMoveIntoIfDraggedFarEnough(_ session: Session, cursorWindowX: CGFloat) -> Section? {
        let distance = Self.distancePastEdgeToSwitchSection


        switch session.section {
        case .regular:
            guard let regularBar else { return nil }
            /// regular is on the right, so the minX is the leftmost
            let regularMinX = regularBar.convert(regularBar.bounds, to: nil).minX
            /// threshold looks like this:
            /// [ pinned ][ regular .......... ]
            ///        ^
            let threshold = regularMinX - distance
            return cursorWindowX < threshold ? .pinned : nil
        case .pinned:
            guard let pinnedBar else { return nil }
            /// pinned max is on the left, so max is the rightmost
            let pinnedMaxX = pinnedBar.convert(pinnedBar.bounds, to: nil).maxX
            /// threshold looks like this:
            /// [ pinned ][ regular .......... ]
            ///               ^
            let threshold = pinnedMaxX + distance
            return cursorWindowX > threshold ? .regular : nil
        }
    }

    /// Moves the tab in `TabManager`. The tab lands at the end of the pinned
    /// tabs or the start of the regular tabs, the spots right next to the edge
    /// it was dragged across.
    ///
    /// Returns `false` when `TabManager` refuses, such as a split tab or a
    /// tab without a url, so the drag stays in its current bar.
    private func moveTab(_ tabID: UUID, from section: Section, to newSection: Section) -> Bool {
        guard let tabManager, section != newSection else { return false }

        switch newSection {
        case .pinned:
            guard let tab = tabManager.tabs.first(where: { $0.id == tabID }) else { return false }
            /// skip the throttle, the regular bar must not be left empty
            return tabManager.pinTab(tab, ignoreLastAddedTab: true)
        case .regular:
            guard let tab = tabManager.pinnedTabs.first(where: { $0.id == tabID }) else { return false }
            return tabManager.unPinTab(tab, at: 0)
        }
    }

    private func bar(for section: Section) -> TopTabsDraggableBar? {
        switch section {
        case .pinned: return pinnedBar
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
