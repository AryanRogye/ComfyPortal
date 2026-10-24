//
//  View+windowTitlebarArea.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import AppKit
import SwiftUI

/// View To Set WindowTitlebarItems + Move TrafficLights
extension View {
    public func windowTitlebarArea<Content: View>(
    leftSpacing : CGFloat = 8,
    /// How far traffic lights should move right
    moveRight : CGFloat = 5,
    /// How far traffic lights should move down
    moveDown  : CGFloat = 10,

        shouldShowContent      : Binding<Bool>,
        shouldHideTrafficLights: Bool,
        @ViewBuilder content   : @escaping () -> Content,
    ) -> some View {
        self
            .background(WindowTitlebarArea(
                moveRight: moveRight,
                moveDown: moveDown,
                leftSpacing: leftSpacing,
                shouldShowContent: shouldShowContent,
                shouldHideTrafficLights: shouldHideTrafficLights,
                content: content
            ))
    }
}

/// When using SwiftUI, this will attach itself as the "background"
/// We set our view to be the "WindowTitlebarAreaView"
/// This value is taking in our
private struct WindowTitlebarArea<Content: View>: NSViewRepresentable {

    /// How far traffic lights should move right
    let moveRight : CGFloat
    /// How far traffic lights should move down
    let moveDown  : CGFloat
    /// How far traffic lights should move away from the left
    let leftSpacing: CGFloat
    @Binding var shouldShowContent : Bool
    var shouldHideTrafficLights : Bool
    var content: Content

    init(
        moveRight : CGFloat,
        moveDown  : CGFloat,
        leftSpacing: CGFloat,
        shouldShowContent: Binding<Bool>,
        shouldHideTrafficLights: Bool,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.moveRight = moveRight
        self.leftSpacing = leftSpacing
        self.moveDown = moveDown
        self._shouldShowContent = shouldShowContent
        self.shouldHideTrafficLights = shouldHideTrafficLights
        self.content = content()
    }

    func makeNSView(context: Context) -> WindowTitlebarAreaView {
        let v = WindowTitlebarAreaView(
            rootView: AnyView(content),
            moveRight: moveRight,
            moveDown: moveDown,
            leftSpacing: leftSpacing
        )
        return v
    }

    func updateNSView(_ nsView: WindowTitlebarAreaView, context: Context) {
        nsView.setContentHidden(!shouldShowContent)
        nsView.updateContent(AnyView(content))
        nsView.toggleTrafficLights(shouldHideTrafficLights)
    }
}

/// Main Window Class Behind SwiftUI View
private class WindowTitlebarAreaView: NSView {

    /// How far traffic lights should move right
    let moveRight : CGFloat
    /// How far traffic lights should move down
    let moveDown  : CGFloat
    /// How far traffic lights should move away from the left
    let leftSpacing: CGFloat


    private var didAttach = false
    private var leadingC: NSLayoutConstraint?
    private var centerYC: NSLayoutConstraint?
    private var heightC: NSLayoutConstraint?

    private let rootView: AnyView
    private lazy var hosting = NSHostingView(rootView: rootView)

    private var originalOrigins: [NSWindow.ButtonType: NSPoint] = [:]
    private var lastMode: String = ""

    private func currentMode(for window: NSWindow) -> String {
        // treat fullscreen vs not fullscreen as different baseline layouts
        window.styleMask.contains(.fullScreen) ? "fs" : "win"
    }

    private var frameObs: NSObjectProtocol?
    private var sharingControlsObs: NSObjectProtocol?
    private var titlebarFrameObs: NSObjectProtocol?
    private weak var observedTitlebarContainer: NSView?
    private var lastHidden: Bool?

    /// Setting up Titlebar
    init(rootView: AnyView, moveRight: CGFloat, moveDown: CGFloat, leftSpacing: CGFloat) {
        self.moveRight = moveRight
        self.moveDown = moveDown
        self.leftSpacing = leftSpacing
        self.rootView = rootView
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        fatalError("Not Implemented")
    }

    /// When view loads, adjust traffic lights, and show titlebar buttons
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        attachIfNeededAndRefresh()
        observeWindow()
    }

    deinit {
        if let frameObs { NotificationCenter.default.removeObserver(frameObs) }
        if let sharingControlsObs { NotificationCenter.default.removeObserver(sharingControlsObs) }
        if let titlebarFrameObs { NotificationCenter.default.removeObserver(titlebarFrameObs) }
    }

    /// Observe the Window
    private func observeWindow() {
        guard let window = unsafe window, frameObs == nil else { return }

        /// Did Resize
        frameObs = NotificationCenter.default.addObserver(
            forName: NSWindow.didResizeNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            self?.attachIfNeededAndRefresh()
        }

        sharingControlsObs = NotificationCenter.default.addObserver(
            forName: .windowSharingControlsDidChange,
            object: window,
            queue: .main
        ) { [weak self] _ in
            self?.attachIfNeededAndRefresh()
        }

        /// Entered Fullscreen
        NotificationCenter.default.addObserver(
            forName: NSWindow.didEnterFullScreenNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async {
                self?.attachIfNeededAndRefresh()
            }
        }

        /// Exited Fullscreen
        NotificationCenter.default.addObserver(
            forName: NSWindow.didExitFullScreenNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            DispatchQueue.main.async {
                self?.attachIfNeededAndRefresh()
            }
        }
    }

    /// Attach SwiftUI Button, And Move Traffic Lights
    private func attachIfNeededAndRefresh(completion: @Sendable @escaping () -> Void = { }) {
        guard let window = unsafe window else { return }
        guard let zoom = window.standardWindowButton(.zoomButton),
              let container = unsafe zoom.superview else { return }

        /// 🔴 🟡 🟢 |<- 8px ->| [your icon]
        let height       : CGFloat = 24

        if !didAttach {
            self.didAttach = true
            hosting.translatesAutoresizingMaskIntoConstraints = false
            container.addSubview(hosting)

            leadingC = hosting.leadingAnchor.constraint(equalTo: zoom.trailingAnchor, constant: leftSpacing)
            centerYC = hosting.centerYAnchor.constraint(equalTo: zoom.centerYAnchor)
            heightC  = hosting.heightAnchor.constraint(equalToConstant: height)

            NSLayoutConstraint.activate([leadingC!, centerYC!, heightC!])
        }
        observeTitlebarContainer(in: window)
        moveTrafficLights(in: window, completion: completion)
    }

    private func observeTitlebarContainer(in window: NSWindow) {
        guard let container = unsafe window.standardWindowButton(.closeButton)?.superview?.superview,
              observedTitlebarContainer !== container else { return }

        if let titlebarFrameObs { NotificationCenter.default.removeObserver(titlebarFrameObs) }
        observedTitlebarContainer = container
        container.postsFrameChangedNotifications = true
        titlebarFrameObs = NotificationCenter.default.addObserver(
            forName: NSView.frameDidChangeNotification,
            object: container,
            queue: .main
        ) { [weak self, weak window] _ in
            guard let self, let window else { return }
            self.positionTitlebarContainer(in: window)
        }
    }

    /// Update the hosting view
    public func updateContent(_ newView: AnyView) {
        hosting.rootView = newView
    }

    public func setContentHidden(_ hidden: Bool) {
        hosting.isHidden = hidden
    }

    public func toggleTrafficLights(_ val: Bool) {
        guard lastHidden != val else { return }
        lastHidden = val


        unsafe window?.standardWindowButton(.closeButton)?.alphaValue = val ? 0 : 1
        unsafe window?.standardWindowButton(.miniaturizeButton)?.alphaValue = val ? 0 : 1
        unsafe window?.standardWindowButton(.zoomButton)?.alphaValue = val ? 0 : 1

        if let window = unsafe window {
            moveTrafficLights(in: window)
        }
    }

    /// Adjust Traffic Light Positions, based on constant values and NSWindow
    private func moveTrafficLights(in window: NSWindow, completion: (@Sendable () -> Void)? = nil) {
        // Keep the buttons inside their native titlebar bounds. Moving only
        // their Y origins draws them outside the parent and leaves the visible
        // controls unreachable by AppKit hit-testing and hover tracking.
        positionTitlebarContainer(in: window)

        func move(_ type: NSWindow.ButtonType) {
            guard let btn = window.standardWindowButton(type) else { return }

            if originalOrigins[type] == nil {
                originalOrigins[type] = btn.frame.origin
            }
            guard let base = originalOrigins[type] else { return }

            let new = NSPoint(x: base.x + moveRight, y: base.y)

            if btn.frame.origin != new {
                btn.setFrameOrigin(new)
            }
        }

        move(.closeButton)
        move(.miniaturizeButton)
        move(.zoomButton)
        completion?()
    }

    private func positionTitlebarContainer(in window: NSWindow) {
        if let button = window.standardWindowButton(.closeButton),
           let titlebar = unsafe button.superview,
           let container = unsafe titlebar.superview,
           let frame = unsafe container.superview {
            let targetY = frame.bounds.maxY - container.frame.height - moveDown
            guard abs(container.frame.minY - targetY) > 0.5 else { return }
            container.setFrameOrigin(NSPoint(
                x: container.frame.minX,
                y: targetY
            ))
        }
    }
}
