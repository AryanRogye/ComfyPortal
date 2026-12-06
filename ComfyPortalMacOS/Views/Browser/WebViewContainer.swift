//
//  WebViewContainer.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/5/26.
//

import WebKit
import Deinit

@DeinitClass
final class WebViewContainer: WKWebView {

    var onFocus: ((Bool) -> Void)?
    var pendingClick: ((CGPoint) -> Void)?
    var isFirstTimeFocusCalled = false
    var isSearchFocused: Bool = false

    override var acceptsFirstResponder: Bool {
        true
    }

    @DeinitAttach
    override init(frame: CGRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frame, configuration: configuration)
        /// Private API exposed through WebKit Fork
        _setShouldSuppressFirstResponderChanges(true)
        allowsMagnification = true
        appearance = AppAppearanceManager.shared.appearance.nsAppearance
    }

    @MainActor
    @DeinitAttach
    deinit {}

    func focus() {
        guard let window else { return }
        if isFirstTimeFocusCalled, isSearchFocused == false {
            let _ = window.makeFirstResponder(self)
        } else {
            isFirstTimeFocusCalled = true
        }
    }

    override func magnify(with event: NSEvent) {
        guard let url,
              let host = url.host?.lowercased(),
              host == "google.com" || host.hasSuffix(".google.com"),
              host == "maps.google.com" || url.path == "/maps" || url.path.hasPrefix("/maps/") else {
            super.magnify(with: event)
            return
        }

        // Our public-SDK WebKit build disables MAC_GESTURE_EVENTS, so it
        // otherwise magnifies the page without offering the pinch to Maps.
        // Deliver a native ctrl-wheel event through WebKit's input pipeline.
        // A JavaScript-dispatched WheelEvent is untrusted and is insufficient.
        guard event.magnification.isFinite,
              let mouseEvent = NSEvent.mouseEvent(
                with: .mouseMoved,
                location: event.locationInWindow,
                modifierFlags: event.modifierFlags.union(.control),
                timestamp: event.timestamp,
                windowNumber: event.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: 0,
                pressure: 0
              ),
              let scrollEvent = mouseEvent.cgEvent?.copy() else { return }

        let delta = Double(event.magnification) * 100
        scrollEvent.type = .scrollWheel
        scrollEvent.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
        scrollEvent.setDoubleValueField(.scrollWheelEventDeltaAxis1, value: delta / 40)
        scrollEvent.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: delta / 40)
        scrollEvent.setDoubleValueField(.scrollWheelEventPointDeltaAxis1, value: delta)
        scrollEvent.setIntegerValueField(.scrollWheelEventScrollPhase, value: Int64(event.phase.rawValue))
        scrollEvent.setIntegerValueField(.scrollWheelEventMomentumPhase, value: 0)

        if let wheelEvent = NSEvent(cgEvent: scrollEvent) {
            super.scrollWheel(with: wheelEvent)
        }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        appearance = AppAppearanceManager.shared.appearance.nsAppearance
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }

    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        guard let window = window else { return }
        let point = window.convertPoint(
            fromScreen: NSEvent.mouseLocation
        )

        let height = window.contentView?.bounds.height ?? 0

        let p = CGPoint(
            x: point.x,
            y: height - point.y
        )

        pendingClick?(p)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }


    /// Triggers when a webview is active
    override func becomeFirstResponder() -> Bool {
        let success = super.becomeFirstResponder()

        if success {
            onFocus?(true)
        }

        return success
    }

    /// Triggers when a webview is not active anymore
    override func resignFirstResponder() -> Bool {
        let success = super.resignFirstResponder()

        if success {
            onFocus?(false)
        }

        return success
    }
}
