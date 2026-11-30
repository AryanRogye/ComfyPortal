//
//  OrbView.swift
//  IconRenderingTestClaude
//

import MetalKit
import SwiftUI

/// Transparent MTKView that renders the orb and turns mouse drags into spin.
final class OrbMetalView: MTKView {
    private var lastDragLocation: NSPoint?

    var orbRenderer: OrbRenderer? {
        didSet {
            delegate = orbRenderer
            orbRenderer?.view = self
            updateOnScreenState()
        }
    }

    init(renderer: OrbRenderer) {
        super.init(frame: .zero, device: renderer.device)
        colorPixelFormat = .bgra8Unorm
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        preferredFramesPerSecond = 120
        framebufferOnly = true
        layer?.isOpaque = false
        orbRenderer = renderer
        delegate = renderer
        renderer.view = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isOpaque: Bool { false }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: Visibility

    /// Watches the window so a covered or minimized window stops drawing.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self, name: NSWindow.didChangeOcclusionStateNotification, object: nil)
        if let window {
            NotificationCenter.default.addObserver(self, selector: #selector(windowOcclusionDidChange), name: NSWindow.didChangeOcclusionStateNotification, object: window)
        }
        updateOnScreenState()
    }

    override func viewDidHide() {
        super.viewDidHide()
        updateOnScreenState()
    }

    override func viewDidUnhide() {
        super.viewDidUnhide()
        updateOnScreenState()
    }

    @objc private func windowOcclusionDidChange(_ notification: Notification) {
        updateOnScreenState()
    }

    private func updateOnScreenState() {
        /// When one renderer is handed between two views (collapsed orb -> stack footer),
        /// the old view leaves the window after the new one took over.
        /// Only the view the renderer currently draws into may pause it.
        guard orbRenderer?.view === self else { return }
        let windowIsVisible = window?.occlusionState.contains(.visible) == true
        orbRenderer?.isOnScreen = windowIsVisible && !isHiddenOrHasHiddenAncestor
    }

    // MARK: Mouse

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .openHand)
    }

    override func mouseDown(with event: NSEvent) {
        lastDragLocation = convert(event.locationInWindow, from: nil)
        orbRenderer?.beginDrag()
        NSCursor.closedHand.push()
    }

    override func mouseDragged(with event: NSEvent) {
        let location = convert(event.locationInWindow, from: nil)
        if let lastDragLocation {
            // Convert to y-up regardless of whether this view is flipped.
            let dy = isFlipped ? lastDragLocation.y - location.y : location.y - lastDragLocation.y
            orbRenderer?.drag(byPoints: CGSize(width: location.x - lastDragLocation.x, height: dy))
        }
        lastDragLocation = location
    }

    override func mouseUp(with event: NSEvent) {
        lastDragLocation = nil
        orbRenderer?.endDrag()
        NSCursor.pop()
    }
}

/// SwiftUI wrapper. Keep a single instance alive and move it between
/// surfaces (see `OrbSurfaceAnchorKey`) so the orb is never re-created.
struct OrbView: NSViewRepresentable {
    let renderer: OrbRenderer

    func makeNSView(context: Context) -> OrbMetalView {
        OrbMetalView(renderer: renderer)
    }

    func updateNSView(_ nsView: OrbMetalView, context: Context) {
        if nsView.orbRenderer !== renderer {
            nsView.orbRenderer = renderer
        }
    }
}

/// Surfaces publish where the orb should sit; the root overlay reads it and
/// animates the one live orb view to that rect.
///
/// Example:
/// ```swift
/// Color.clear.frame(width: 200, height: 200)
///     .anchorPreference(key: OrbSurfaceAnchorKey.self, value: .bounds) { $0 }
/// ```
struct OrbSurfaceAnchorKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

extension View {
    /// Marks this view as the spot the shared orb should fly to.
    func orbSurfaceAnchor(isActive: Bool = true) -> some View {
        anchorPreference(key: OrbSurfaceAnchorKey.self, value: .bounds) { isActive ? $0 : nil }
    }

    /// Hosts the shared orb in an overlay that follows whichever surface is active.
    func orbHost(renderer: OrbRenderer) -> some View {
        overlayPreferenceValue(OrbSurfaceAnchorKey.self) { anchor in
            GeometryReader { proxy in
                let rect = anchor.map { proxy[$0] } ?? .zero
                OrbView(renderer: renderer)
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
                    .opacity(anchor == nil ? 0 : 1)
            }
        }
    }
}
