import AppKit
import WebKit

/// Owned by the tab, so switching SwiftUI wrappers does not destroy an OAuth popup.
@MainActor
final class WebPopupPresenter: NSObject, WKUIDelegate, WKNavigationDelegate, NSWindowDelegate {
    private var windows: [ObjectIdentifier: NSWindow] = [:]
    private var observations: [ObjectIdentifier: [NSKeyValueObservation]] = [:]

    static func canOpen(_ action: WKNavigationAction) -> Bool {
        guard action.navigationType == .linkActivated || action.navigationType == .other,
              let url = action.request.url else { return false }
        // Login buttons can live in cross-origin iframes and open a blank window
        // before navigating it. WebKit enforces the user-gesture requirement.
        return ["https", "http"].contains(url.scheme?.lowercased() ?? "")
            || url.absoluteString == "about:blank"
    }

    func open(
        from opener: WKWebView,
        configuration: WKWebViewConfiguration,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView {
        // Use WebKit's exact configuration and let WebKit perform the initial
        // navigation. Replaying its request loses the opener and can lose POST data.
        let popup = WKWebView(frame: .zero, configuration: configuration)
        popup.customUserAgent = opener.customUserAgent
        popup.allowsBackForwardNavigationGestures = true
        popup.uiDelegate = self
        popup.navigationDelegate = self
#if DEBUG
        popup.isInspectable = true
#endif

        let screenSize = opener.window?.screen?.visibleFrame.size
            ?? NSScreen.main?.visibleFrame.size ?? NSSize(width: 1200, height: 900)
        let width = min(max(windowFeatures.width?.doubleValue ?? 520, 400), screenSize.width)
        let height = min(max(windowFeatures.height?.doubleValue ?? 680, 400), max(400, screenSize.height - 80))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 400, height: 400)
        window.title = "New Window"
        window.contentView = popup
        window.delegate = self

        let id = ObjectIdentifier(popup)
        windows[id] = window
        observations[id] = [
            popup.observe(\.title, options: [.new]) { [weak self] popup, _ in
                Task { @MainActor [weak self, weak popup] in
                    guard let popup else { return }
                    self?.updateTitle(for: popup)
                }
            },
            popup.observe(\.url, options: [.new]) { [weak self] popup, _ in
                Task { @MainActor [weak self, weak popup] in
                    guard let popup else { return }
                    self?.updateTitle(for: popup)
                }
            }
        ]
        window.center()
        window.makeKeyAndOrderFront(nil)
        return popup
    }

    func handleNewWindow(
        from webView: WKWebView,
        configuration: WKWebViewConfiguration,
        navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard navigationAction.targetFrame == nil, Self.canOpen(navigationAction) else { return nil }

        // A normal target=_blank link should follow the browser's existing
        // same-tab behavior. Only scripted window.open calls need a separate
        // browsing context for window.opener, postMessage, and window.close.
        if navigationAction.navigationType == .linkActivated {
            webView.load(navigationAction.request)
            return nil
        }

        return open(from: webView, configuration: configuration, windowFeatures: windowFeatures)
    }

    private func updateTitle(for popup: WKWebView) {
        guard let window = windows[ObjectIdentifier(popup)] else { return }
        // Keep the actual origin visible, including during authentication redirects.
        let origin = popup.url?.host ?? ""
        let title = popup.title.flatMap { $0.isEmpty ? nil : $0 } ?? "New Window"
        window.title = origin.isEmpty ? title : "\(origin) — \(title)"
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        handleNewWindow(
            from: webView,
            configuration: configuration,
            navigationAction: navigationAction,
            windowFeatures: windowFeatures
        )
    }

    func webViewDidClose(_ webView: WKWebView) {
        windows[ObjectIdentifier(webView)]?.close()
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow,
              let popup = window.contentView as? WKWebView else { return }
        popup.stopLoading()
        popup.uiDelegate = nil
        popup.navigationDelegate = nil
        let id = ObjectIdentifier(popup)
        observations.removeValue(forKey: id)
        windows.removeValue(forKey: id)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        showFailure(error, in: webView)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showFailure(error, in: webView)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        showFailure(NSError(domain: WKError.errorDomain, code: WKError.webContentProcessTerminated.rawValue), in: webView)
    }

    private func showFailure(_ error: Error, in popup: WKWebView) {
        let nsError = error as NSError
        guard !(nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled),
              let window = windows[ObjectIdentifier(popup)],
              window.attachedSheet == nil else { return }
        let alert = NSAlert()
        alert.messageText = "Unable to load this window"
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: "Retry")
        alert.addButton(withTitle: "Close")
        alert.beginSheetModal(for: window) { [weak popup, weak window] response in
            if response == .alertFirstButtonReturn {
                popup?.reload()
            } else {
                window?.close()
            }
        }
    }

    func closeAll() {
        for window in windows.values {
            window.delegate = nil
            (window.contentView as? WKWebView)?.stopLoading()
            window.close()
        }
        observations.removeAll()
        windows.removeAll()
    }

    @MainActor deinit {
        closeAll()
    }
}
