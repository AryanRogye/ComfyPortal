//
//  WebViewHost.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/5/26.
//

import AppKit

/// Keeps SwiftUI's temporary zero size from shrinking the web view and losing its scroll position.
final class WebViewHost: NSView {
    override func resizeSubviews(withOldSize oldSize: NSSize) {
        /// Do not let autoresizing collapse the viewport during attachment.
        guard bounds.width > 0, bounds.height > 0 else { return }
        if let webView = subviews.first(where: { $0 is WebViewContainer }) {
            /// Set the bounds to be the parent while resizing
            webView.frame = bounds
        } else {
            /// WebKit's fullscreen placeholder still needs ordinary autoresizing.
            super.resizeSubviews(withOldSize: oldSize)
        }
        needsLayout = true
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        needsLayout = true
    }

    override func layout() {
        super.layout()
        guard window != nil, bounds.width > 0, bounds.height > 0 else { return }
        /// Fullscreen uses a placeholder here; never resize the reparented web view.
        guard let webView = subviews.first(where: { $0 is WebViewContainer }) else { return }
        webView.frame = bounds
        webView.layoutSubtreeIfNeeded()
    }
}
