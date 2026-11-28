//
//  TopTabsDragController.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/28/26.
//

import AppKit

@MainActor
final class TopTabsDragController {

    enum Section {
        case pinned
        case regular
    }

    private struct Session {
        let tabID: UUID
        let section: Section
        var sectionStartWindowX: CGFloat
        weak var window: NSWindow?
    }

    weak var pinnedBar: PinnedTabsTopBarView?
    weak var regularBar: RegularTabsTopBarView?
    weak var tabManager: TabManager?

    private var session: Session?
    private var eventMonitor: Any?

    public func beginDrag(tabID: UUID, in section: Section, with event: NSEvent) {
        if session != nil {
            /// stop drag because this means we started a new drag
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

            /// if we unclicked then we can stop the dragging
            if event.type == .leftMouseUp {
                self.endDrag()
                return event
            }

            self.continueDrag(with: event)

            return nil
        }
    }
}

extension TopTabsDragController {

    private func continueDrag(with event: NSEvent) {
        guard var session else { return }

        if let window = session.window, window.isMovable {
            window.isMovable = false
            AppLogging[.windowBehavior].log("[TopTabsDragController] Window Movable Set To \(window.isMovable)")
        }

        let cursorWindowX = event.locationInWindow.x

//        if let newSection = sectionToMoveIntoIfDraggedFarEnough(session, cursorWindowX: cursorWindowX),
//           moveTab(session.tabID, from: session.section, to: newSection) {
//            /// The old bar would otherwise keep a stale `draggingTabID` around
//            bar(for: session.section)?.forgetTabDrag()
//            session.section = newSection
//            session.sectionStartWindowX = cursorWindowX
//            self.session = session
//
//            NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
//        }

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

        let sectionView = bar(for: session.section)
        sectionView?.endTabDrag(withID: session.tabID)

        if let window = session.window {
            window.isMovable = true
        }
    }
}

extension TopTabsDragController {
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
