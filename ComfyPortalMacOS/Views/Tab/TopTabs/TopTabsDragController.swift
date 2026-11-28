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

    /// How far past the edge of its own bar the cursor has to go before a tab
    /// moves to the other bar. Large enough that reordering the first regular
    /// tab or the last pinned tab never moves it by accident.
    static let distancePastEdgeToSwitchSection: CGFloat = 40

    private struct Session {
        let tabID: UUID
        var section: Section
        /// Where the cursor was when the tab entered its current section.
        /// The bar uses it to work out where on the tab the user is holding it.
        var sectionStartWindowX: CGFloat
        weak var window: NSWindow?
    }

    weak var pinnedBar: PinnedTabsTopBarView?
    weak var regularBar: RegularTabsTopBarView?
    weak var tabManager: TabManager?

    private var session: Session?
    private var eventMonitor: Any?

    /// Called from a tab's `mouseDown`
    func beginDrag(tabID: UUID, in section: Section, with event: NSEvent) {
        if session != nil {
            endDrag()
        }

        session = Session(
            tabID: tabID,
            section: section,
            sectionStartWindowX: event.locationInWindow.x,
            window: event.window
        )

        eventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            guard let self else { return event }
            if event.type == .leftMouseUp {
                self.endDrag()
                return event
            }
            self.continueDrag(with: event)
            /// The tab owns this gesture, nothing behind it should see the drag
            return nil
        }
    }
}

// MARK: - Drag Lifecycle
extension TopTabsDragController {

    private func continueDrag(with event: NSEvent) {
        guard var session else { return }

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

            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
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

    private func endDrag() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
        }
        eventMonitor = nil

        guard let session else { return }
        self.session = nil

        bar(for: session.section)?.endTabDrag(withID: session.tabID)

        if let window = session.window {
            window.isMovable = true
            AppLogging[.windowBehavior].log("[TopTabsDragController] Window Movable Set To \(window.isMovable)")
        }
    }
}

// MARK: - Switching Sections
extension TopTabsDragController {

    /// Returns the other section once the cursor is far enough past the edge
    /// the two bars share, otherwise `nil`.
    ///
    /// Each direction measures from the bar the tab is leaving, so after a
    /// switch the cursor has to come all the way back before it switches again.
    private func sectionToMoveIntoIfDraggedFarEnough(_ session: Session, cursorWindowX: CGFloat) -> Section? {
        let distance = Self.distancePastEdgeToSwitchSection

        switch session.section {
        case .regular:
            guard let regularBar else { return nil }
            let regularMinX = regularBar.convert(regularBar.bounds, to: nil).minX
            return cursorWindowX < regularMinX - distance ? .pinned : nil
        case .pinned:
            guard let pinnedBar else { return nil }
            let pinnedMaxX = pinnedBar.convert(pinnedBar.bounds, to: nil).maxX
            return cursorWindowX > pinnedMaxX + distance ? .regular : nil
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
