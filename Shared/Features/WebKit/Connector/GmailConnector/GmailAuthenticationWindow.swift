//
//  GmailAuthenticationWindow.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 1/1/27.
//

#if os(macOS)
import WebKit

@MainActor
final class GmailAuthenticationWindow: NSObject, NSWindowDelegate, WKNavigationDelegate {

    private var window: NSWindow?
    private var mailboxCheck: Task<Void, Never>?
    var onAuthenticated: (() -> Void)?

    public func createAuthenticationWindow() {

        if let window {
            window.makeKeyAndOrderFront(nil)
            return
        }

        // Let Gmail reuse an existing session or redirect to sign-in.
        guard let url = URL(string: "https://mail.google.com/mail/u/0/") else {
            print("Cant Create GmailAuthentication Window")
            return
        }

        let size = NSSize(width: 520, height: 680)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: size.width, height: size.height),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 400, height: 400)
        window.title = "Gmail"

        let webView = createWebView(url: url, size: size)
        window.contentView = webView
        window.delegate = self
        window.center()
        window.makeKeyAndOrderFront(nil)
        self.window = window
    }

    func windowWillClose(_ notification: Notification) {
        mailboxCheck?.cancel()
        mailboxCheck = nil
        (window?.contentView as? WKWebView)?.stopLoading()
        window = nil
    }

    private func createWebView(
        url: URL,
        size: NSSize
    ) -> WKWebView {

        let config = WKWebViewConfiguration()
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsAirPlayForMediaPlayback = true
        config.preferences.inactiveSchedulingPolicy = .none
        config.websiteDataStore = GmailPersistenceStore.dataStore

        let wv = WKWebView(frame: NSRect(origin: .zero, size: size), configuration: config)
        wv.allowsBackForwardNavigationGestures = false
        wv.isInspectable = false

        wv.navigationDelegate = self
        wv.load(URLRequest(url: url))
        return wv
    }
}

// MARK: - Authentication

extension GmailAuthenticationWindow {
    static func isMailboxURL(_ url: URL?) -> Bool {
        guard let url, url.scheme == "https", url.host == "mail.google.com",
              url.port == nil || url.port == 443 else { return false }
        return url.path.range(of: #"^/mail/u/[0-9]+/?$"#, options: .regularExpression) != nil
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        mailboxCheck?.cancel()
    }

    /// Gmail can finish navigating before the mailbox interface appears.
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        mailboxCheck?.cancel()
        guard Self.isMailboxURL(webView.url) else { return }

        mailboxCheck = Task { [weak self, weak webView] in
            guard let webView else { return }
            for _ in 0..<60 {
                guard !Task.isCancelled, Self.isMailboxURL(webView.url) else { return }
                let ready = try? await webView.evaluateJavaScript("""
                    !!document.querySelector('[role="main"]') &&
                    !!document.querySelector('[role="navigation"]')
                    """)
                guard !Task.isCancelled else { return }
                if ready as? Bool == true, Self.isMailboxURL(webView.url),
                   let self, let window = self.window, window.contentView === webView {
                    window.close()
                    self.onAuthenticated?()
                    return
                }
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }
}
#endif
