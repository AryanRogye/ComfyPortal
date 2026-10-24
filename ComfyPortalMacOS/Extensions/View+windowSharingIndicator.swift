import AppKit
import ObjectiveC.runtime
import SwiftUI

extension View {
    /// Experimental private-AppKit placement for the system window-sharing pill.
    func windowSharingIndicatorFollowsTrafficLights(
        moveRight: CGFloat = 0,
        moveDown: CGFloat = 15
    ) -> some View {
        background(WindowSharingIndicatorAttachment(moveRight: moveRight, moveDown: moveDown))
    }
}

private struct WindowSharingIndicatorAttachment: NSViewRepresentable {
    let moveRight: CGFloat
    let moveDown: CGFloat

    func makeNSView(context: Context) -> WindowSharingIndicatorView {
        WindowSharingIndicatorView()
    }

    func updateNSView(_ nsView: WindowSharingIndicatorView, context: Context) {
        nsView.moveRight = moveRight
        nsView.moveDown = moveDown
    }

    static func dismantleNSView(_ nsView: WindowSharingIndicatorView, coordinator: ()) {
        nsView.stopObserving()
    }
}

private final class WindowSharingIndicatorView: NSView {
    var moveRight: CGFloat = 0
    var moveDown: CGFloat = 15
    private weak var observedWindow: NSWindow?
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stopObserving()
        guard let window = unsafe window else { return }
        observedWindow = window
        SharingIndicatorLayoutHook.register(self, for: window)
    }

    func stopObserving() {
        if let observedWindow {
            SharingIndicatorLayoutHook.unregister(self, for: observedWindow)
        }
        observedWindow = nil
    }


}

/// Adjust AppKit's computed origin before it positions and renders the pill.
/// Moving the view afterward can leave a second system-rendered pill behind.
@MainActor
private enum SharingIndicatorLayoutHook {
    private static let attachments = NSMapTable<NSWindow, WindowSharingIndicatorView>.weakToWeakObjects()
    private static var installed = false

    static func register(_ attachment: WindowSharingIndicatorView, for window: NSWindow) {
        attachments.setObject(attachment, forKey: window)
        guard !installed, let frame = unsafe window.contentView?.superview else { return }
        let selector = NSSelectorFromString("_sharingIndicatorAlignmentOriginFromSize:")
        guard let method = class_getInstanceMethod(type(of: frame), selector),
              let encoding = method_getTypeEncoding(method),
              String(cString: encoding) == "{CGPoint=dd}32@0:8{CGSize=dd}16" else { return }
        let original = method_getImplementation(method)
        let replacement: @convention(block) (NSView, NSSize) -> NSPoint = { frame, size in
            MainActor.assumeIsolated {
                typealias Alignment = @convention(c) (AnyObject, Selector, NSSize) -> NSPoint
                let origin = unsafeBitCast(original, to: Alignment.self)(frame, selector, size)
                guard let window = unsafe frame.window,
                      let attachment = attachments.object(forKey: window) else { return origin }
                return NSPoint(
                    x: origin.x + attachment.moveRight,
                    y: origin.y + (frame.isFlipped ? attachment.moveDown : -attachment.moveDown)
                )
            }
        }
        method_setImplementation(method, imp_implementationWithBlock(replacement as AnyObject))
        installSharingControlsHook(on: type(of: frame))
        installed = true
    }

    private static func installSharingControlsHook(on frameClass: AnyClass) {
        let selector = NSSelectorFromString("_updateButtonsForWindowSharingSession")
        guard let method = class_getInstanceMethod(frameClass, selector),
              let encoding = method_getTypeEncoding(method),
              String(cString: encoding) == "v16@0:8" else { return }
        let original = method_getImplementation(method)
        let replacement: @convention(block) (NSView) -> Void = { frame in
            MainActor.assumeIsolated {
                typealias Update = @convention(c) (AnyObject, Selector) -> Void
                unsafeBitCast(original, to: Update.self)(frame, selector)
                guard let window = unsafe frame.window,
                      attachments.object(forKey: window) != nil else { return }
                // AppKit resets the standard buttons when the pill disappears.
                // Reapply the custom layout after that native layout completes.
                DispatchQueue.main.async { [weak window] in
                    guard let window else { return }
                    let getter = NSSelectorFromString("sharingIndicator")
                    guard window.responds(to: getter),
                          window.perform(getter)?.takeUnretainedValue() == nil else { return }
                    NotificationCenter.default.post(name: .windowSharingControlsDidChange, object: window)
                }
            }
        }
        method_setImplementation(method, imp_implementationWithBlock(replacement as AnyObject))
    }

    static func unregister(_ attachment: WindowSharingIndicatorView, for window: NSWindow) {
        if attachments.object(forKey: window) === attachment {
            attachments.removeObject(forKey: window)
        }
    }
}

extension Notification.Name {
    static let windowSharingControlsDidChange = Notification.Name("ComfyPortal.windowSharingControlsDidChange")
}
