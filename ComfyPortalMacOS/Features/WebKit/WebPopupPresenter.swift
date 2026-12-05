import AppKit
import WebKit

enum WindowRequestResult {
    case rejected
    case handled
    case openInTab(URL)
    case popup(WKWebView)
}

/// The tab owns this presenter so its sign-in windows survive SwiftUI view updates.
@MainActor
final class WebPopupPresenter: NSObject, WKUIDelegate, WKNavigationDelegate, NSWindowDelegate {
    private struct Popup {
        let window: NSWindow
        let titleObservations: [NSKeyValueObservation]
    }

    private var popups: [ObjectIdentifier: Popup] = [:]

    /// Shared by the tab's navigation policy and the UI delegate's window request handler.
    /// A nil target frame means WebKit is asking for a new browsing context. Login
    /// buttons can open `about:blank` from an iframe and set its location later.
    /// The browser's WebKit configuration controls whether scripts can open windows automatically.
    static func canOpen(_ action: WKNavigationAction) -> Bool {
        guard action.targetFrame == nil,
                action.navigationType == .linkActivated ||
                action.navigationType == .other,
                let url = action.request.url else { return false }


        return ["https", "http"].contains(url.scheme?.lowercased() ?? "")
            || url.absoluteString == "about:blank"
    }

    /// Routes requests from both the browser tab's UI delegate and existing popups.
    /// Link clicks load in the originating view. Scripted requests with window features
    /// or an initial blank page keep a separate window for sign-in flows.
    func handleNewWindow(
        from webView: WKWebView,
        configuration: WKWebViewConfiguration,
        navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WindowRequestResult {
        guard Self.canOpen(navigationAction), let url = navigationAction.request.url else {
            return .rejected
        }

        if navigationAction.navigationType == .linkActivated {
            webView.load(navigationAction.request)
            // Returning handled declines WebKit's request for a separate web view.
            return .handled
        }

        // Some sign-in scripts open a blank window and set its location afterward.
        let isPopup = url.absoluteString == "about:blank"
            || windowFeatures.width != nil
            || windowFeatures.height != nil
            || windowFeatures.x != nil
            || windowFeatures.y != nil
            || windowFeatures.allowsResizing?.boolValue == false

        if isPopup {
            return .popup(openPopupWindow(from: webView, configuration: configuration, windowFeatures: windowFeatures))
        }
        return .openInTab(url)
    }

    /// Closes every popup when its owning tab is torn down.
    func closeAll() {
        for popup in Array(popups.values) {
            tearDownPopup(in: popup.window)
            popup.window.close()
        }
    }

    @MainActor deinit {
        closeAll()
    }
}

// MARK: - Window Lifecycle

extension WebPopupPresenter {
    /// Builds the window around a web view created with the configuration WebKit supplied.
    /// Returning this view lets WebKit load the original request with its opener and POST data.
    private func openPopupWindow(
        from opener: WKWebView,
        configuration: WKWebViewConfiguration,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView {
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

        let titleObservations = [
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
        popups[ObjectIdentifier(popup)] = Popup(window: window, titleObservations: titleObservations)
        window.center()
        window.makeKeyAndOrderFront(nil)
        return popup
    }

    private func updateTitle(for popup: WKWebView) {
        guard let window = popups[ObjectIdentifier(popup)]?.window else { return }
        // Show the current host alongside the page-controlled title during sign-in redirects.
        let host = popup.url?.host ?? ""
        let title = popup.title.flatMap { $0.isEmpty ? nil : $0 } ?? "New Window"
        window.title = host.isEmpty ? title : "\(host) — \(title)"
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        tearDownPopup(in: window)
    }

    /// Drops title observations and detaches delegates before stopping the load.
    private func tearDownPopup(in window: NSWindow) {
        guard let webView = window.contentView as? WKWebView,
              let popup = popups.removeValue(forKey: ObjectIdentifier(webView)) else { return }
        for observation in popup.titleObservations {
            observation.invalidate()
        }
        window.delegate = nil
        webView.uiDelegate = nil
        webView.navigationDelegate = nil
        webView.stopLoading()
    }
}

// MARK: - WebKit Window Requests

extension WebPopupPresenter {
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        let result = handleNewWindow(
            from: webView,
            configuration: configuration,
            navigationAction: navigationAction,
            windowFeatures: windowFeatures
        )
        switch result {
        case .rejected, .handled:
            return nil
        case .openInTab:
            // A popup has no tab-opening callback. Keep the child window connected to its opener.
            return openPopupWindow(from: webView, configuration: configuration, windowFeatures: windowFeatures)
        case .popup(let popup):
            return popup
        }
    }

    func webViewDidClose(_ webView: WKWebView) {
        popups[ObjectIdentifier(webView)]?.window.close()
    }
}

// MARK: - Navigation Failures

extension WebPopupPresenter {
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
              let window = popups[ObjectIdentifier(popup)]?.window,
              window.attachedSheet == nil else { return }
        let alert = NSAlert()
        alert.messageText = "Unable to load this window"
        alert.informativeText = error.localizedDescription
        alert.addButton(withTitle: "Retry")
        alert.addButton(withTitle: "Close")
        alert.beginSheetModal(for: window) { [weak popup, weak window] response in
            if response == .alertFirstButtonReturn {
                // If a provisional load failed, the current page can still be the previous one.
                popup?.reload()
            } else {
                window?.close()
            }
        }
    }
}
