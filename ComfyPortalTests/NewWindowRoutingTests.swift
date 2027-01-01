//
//  NewWindowRoutingTests.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/21/26.
//

import Testing
@testable import ComfyPortal
import AppKit
import WebKit
import Hummingbird

/// Recreates how real sites ask for a new window, so each one is checked against
/// the tab-or-popup decision in `WebPopupPresenter.handleNewWindow`.
///
/// Each fixture copies what the live site was observed doing on 2026-12-21:
/// - ChatGPT: a `target="_blank"` link whose click handler cancels the click and calls
///   `window.open(href, "_blank", "noopener,noreferrer")`. Should open a new tab.
/// - Reddit "Continue with Google": Google's script calls `window.open` on a cross-origin
///   sign-in URL with a named window and full window features. Should open a popup.
/// - ServiceNow "Start building": a button inside nested shadow roots cancels the click
///   and submits a hidden `<form method="post" target="_blank">`. Should open a new tab
///   that still receives the POST body.
@Suite(.serialized)
@MainActor
struct NewWindowRoutingTests {
    /// Different from `LocalHostTabTests` so the two suites never fight over a port.
    private let port = 8766

    private var pageURL: URL {
        URL(string: "http://127.0.0.1:\(port)/new-window")!
    }

    private var destinationURL: URL {
        URL(string: "http://127.0.0.1:\(port)/new-window/destination?token=chatgpt")!
    }

    /// Lives on `localhost` so the sign-in window is cross-origin from the `127.0.0.1` page,
    /// like accounts.google.com is from reddit.com.
    private var signInURL: URL {
        URL(string: "http://localhost:\(port)/new-window/oauth/auth?client_id=test&response_mode=form_post")!
    }

    private var instanceLoginURL: URL {
        URL(string: "http://127.0.0.1:\(port)/new-window/instance/login.do")!
    }

    // MARK: - Tests

    @Test func `ChatGPT style link that calls window open with noopener opens a new tab`() async throws {
        try await withNewWindowPage { webView, manager in
            let tabCount = manager.tabs.count
            try await click("document.getElementById('chatgpt-link')", in: webView)

            let newTab = try await waitForNewActiveTab(in: manager, after: tabCount, besides: webView)
            try await waitForPage(newTab, at: destinationURL)
            #expect(try await pageText(in: newTab) == "token=chatgpt")
            #expect(webView.url == pageURL)
            #expect(popupWindow(at: destinationURL) == nil)

            /// `noopener` makes window.open return null, so the page keeps no handle to the tab.
            let returnedWindow = try await webView.evaluateJavaScript("window.chatGPTOpenReturned === null") as? Bool
            #expect(returnedWindow == true)
        }
    }

    @Test func `Google sign in style window open with window features opens a popup that can message its opener`() async throws {
        try await withNewWindowPage { webView, manager in
            let tabCount = manager.tabs.count
            try await click("document.getElementById('google-sign-in')", in: webView)

            let popup = try await waitForPopup(at: signInURL)
            #expect(manager.tabs.count == tabCount)
            #expect(webView.url == pageURL)

            let returnedWindow = try await webView.evaluateJavaScript("window.signInWindowOpened") as? Bool
            #expect(returnedWindow == true)

            /// The sign-in page posts its result back through window.opener.
            let message: String = try await waitForValue {
                try await webView.evaluateJavaScript("window.signInResult ?? null") as? String
            }
            #expect(message == "credential")
            #expect(popup.url == signInURL)
        }
    }

    @Test func `ServiceNow style hidden POST form opens a new tab that receives the POST body`() async throws {
        try await withNewWindowPage { webView, manager in
            let tabCount = manager.tabs.count
            try await click(
                "document.querySelector('fixture-app').shadowRoot.querySelector('fixture-navigation').shadowRoot.getElementById('start-building')",
                in: webView
            )

            let newTab = try await waitForNewActiveTab(in: manager, after: tabCount, besides: webView)
            try await waitForPage(newTab, at: instanceLoginURL)
            /// A GET here means the tab reloaded the URL and dropped the form data.
            #expect(try await pageText(in: newTab) == "user_name=admin&sys_action=sysverb_login&user_password=dev-password")
            #expect(webView.url == pageURL)
            #expect(popupWindow(at: instanceLoginURL) == nil)
        }
    }

    /// WebKit's configuration copy keeps the opener's `WKUserContentController`.
    /// If the new tab reuses it, every script `WebViewModel` adds lands in the opener
    /// too, and runs twice in both tabs.
    @Test func `Tab opened from a POST form gets its own scripts instead of sharing the opener's`() async throws {
        try await withNewWindowPage { webView, manager in
            let tabCount = manager.tabs.count
            let openerScriptCount = webView.configuration.userContentController.userScripts.count
            try await click(
                "document.querySelector('fixture-app').shadowRoot.querySelector('fixture-navigation').shadowRoot.getElementById('start-building')",
                in: webView
            )

            let newTab = try await waitForNewActiveTab(in: manager, after: tabCount, besides: webView)
            try await waitForPage(newTab, at: instanceLoginURL)
            #expect(newTab.configuration.userContentController !== webView.configuration.userContentController)
            #expect(webView.configuration.userContentController.userScripts.count == openerScriptCount)
        }
    }

    /// Closing a tab removes all of its script message handlers. When the controller is
    /// shared, that also strips the opener's notification and password manager handlers.
    @Test func `Closing a tab opened from a POST form keeps the opener's message handlers`() async throws {
        try await withNewWindowPage { webView, manager in
            let hasNotificationHandler = "!!window.webkit?.messageHandlers?.notificationPermission"
            #expect(try await webView.evaluateJavaScript(hasNotificationHandler) as? Bool == true)

            let tabCount = manager.tabs.count
            try await click(
                "document.querySelector('fixture-app').shadowRoot.querySelector('fixture-navigation').shadowRoot.getElementById('start-building')",
                in: webView
            )
            let newWebView = try await waitForNewActiveTab(in: manager, after: tabCount, besides: webView)
            try await waitForPage(newWebView, at: instanceLoginURL)

            /// Show the new tab the way `WebView` would, then close it.
            let newViewModel = try #require(manager.activeTab)
            let newCoordinator = makeCoordinator(for: newViewModel, in: manager)
            newCoordinator.attach(to: newWebView)
            let newTab = try #require(manager.tabs.first { $0.webViewModel === newViewModel })
            manager.closeTab(tab: newTab)
            withExtendedLifetime(newCoordinator) {}

            #expect(manager.tabs.count == tabCount)
            #expect(try await webView.evaluateJavaScript(hasNotificationHandler) as? Bool == true)
        }
    }
}

// MARK: - Fixture Server

extension NewWindowRoutingTests {
    private func makeServer() -> Application<RouterResponder<BasicRequestContext>> {
        let router = Router()

        router.get("/new-window") { _, _ in
            Response(
                status: .ok,
                headers: [.contentType: "text/html; charset=utf-8"],
                body: .init(byteBuffer: ByteBuffer(string: """
                    <!DOCTYPE html>
                    <html>
                    <head><title>New Window Routing</title></head>
                    <body>
                        <!-- ChatGPT: a real target=_blank link, but the click is replaced by window.open. -->
                        <a id="chatgpt-link" data-d-component="link" rel="noopener noreferrer" target="_blank"
                           href="/new-window/destination?token=chatgpt"><span>https://example.com</span></a>

                        <!-- Google Identity Services: a named window with every window feature set. -->
                        <button id="google-sign-in">Continue with Google</button>

                        <!-- ServiceNow: the button lives two shadow roots deep. -->
                        <fixture-app></fixture-app>

                        <script>
                            document.getElementById('chatgpt-link').addEventListener('click', event => {
                                event.preventDefault();
                                window.chatGPTOpenReturned = window.open(event.currentTarget.href, '_blank', 'noopener,noreferrer');
                            });

                            window.addEventListener('message', event => {
                                if (event.origin === 'http://localhost:' + location.port) {
                                    window.signInResult = event.data;
                                }
                            });
                            document.getElementById('google-sign-in').addEventListener('click', () => {
                                const popup = window.open(
                                    'http://localhost:' + location.port + '/new-window/oauth/auth?client_id=test&response_mode=form_post',
                                    'g_credential_picker_fixture',
                                    'toolbar=no,location=no,directories=no,status=no,menubar=no,scrollbars=no,resizable=no,copyhistory=no,width=590,height=830,top=125,left=665'
                                );
                                window.signInWindowOpened = !!popup;
                            });

                            customElements.define('fixture-navigation', class extends HTMLElement {
                                constructor() {
                                    super();
                                    const root = this.attachShadow({ mode: 'open' });
                                    root.innerHTML = '<header><nav><div><button id="start-building">Start building</button></div></nav></header>';
                                    root.getElementById('start-building').addEventListener('click', event => {
                                        event.preventDefault();
                                        const form = document.createElement('form');
                                        form.method = 'post';
                                        form.action = '/new-window/instance/login.do';
                                        form.target = '_blank';
                                        for (const [name, value] of [['user_name', 'admin'], ['sys_action', 'sysverb_login'], ['user_password', 'dev-password']]) {
                                            const input = document.createElement('input');
                                            input.type = 'hidden';
                                            input.name = name;
                                            input.value = value;
                                            form.appendChild(input);
                                        }
                                        document.body.appendChild(form);
                                        form.submit();
                                    });
                                }
                            });
                            customElements.define('fixture-app', class extends HTMLElement {
                                constructor() {
                                    super();
                                    this.attachShadow({ mode: 'open' }).innerHTML = '<fixture-navigation></fixture-navigation>';
                                }
                            });
                        </script>
                    </body>
                    </html>
                    """))
            )
        }

        router.get("/new-window/destination") { request, _ in
            Response(
                status: .ok,
                headers: [.contentType: "text/plain; charset=utf-8"],
                body: .init(byteBuffer: ByteBuffer(string: request.uri.query ?? ""))
            )
        }

        /// Stays open like Google's account picker and reports back to the opener.
        router.get("/new-window/oauth/auth") { _, _ in
            Response(
                status: .ok,
                headers: [.contentType: "text/html; charset=utf-8"],
                body: .init(byteBuffer: ByteBuffer(string: """
                    <!DOCTYPE html>
                    <html>
                    <head><title>Choose an account</title></head>
                    <body>
                        <p>Choose an account</p>
                        <script>
                            if (window.opener) {
                                window.opener.postMessage('credential', 'http://127.0.0.1:' + location.port);
                            }
                        </script>
                    </body>
                    </html>
                    """))
            )
        }

        /// Echoes the POST body so the test can see the form data arrived.
        router.post("/new-window/instance/login.do") { request, _ in
            let body = try await request.body.collect(upTo: 1024)
            return Response(
                status: .ok,
                headers: [.contentType: "text/plain; charset=utf-8"],
                body: .init(byteBuffer: body)
            )
        }

        /// Reached only when a tab reloads the login URL without the form data.
        router.get("/new-window/instance/login.do") { _, _ in
            Response(
                status: .ok,
                headers: [.contentType: "text/plain; charset=utf-8"],
                body: .init(byteBuffer: ByteBuffer(string: "missing-post-body"))
            )
        }

        return Application(
            router: router,
            configuration: .init(address: .hostname("127.0.0.1", port: port))
        )
    }
}

// MARK: - Browser Harness

extension NewWindowRoutingTests {
    /// Starts the fixture server, loads the page in a real tab with the browser's
    /// coordinator, and stops the server afterward even if the test throws.
    ///
    /// The coordinator's `onOpenUrl` adds a tab the same way `BrowserContentView` does.
    private func withNewWindowPage(
        _ operation: (WKWebView, TabManager) async throws -> Void
    ) async throws {
        let server = makeServer()
        let serverTask = Task { try await server.runService() }

        /// Wait for the server to fully stop so the next test can bind the same port.
        do {
            try await runNewWindowPage(operation)
        } catch {
            serverTask.cancel()
            _ = await serverTask.result
            throw error
        }
        serverTask.cancel()
        _ = await serverTask.result
    }

    private func runNewWindowPage(
        _ operation: (WKWebView, TabManager) async throws -> Void
    ) async throws {
        let _: Bool = try await waitForValue {
            guard let (_, response) = try? await URLSession.shared.data(from: pageURL),
                  (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return true
        }

        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let vm = try #require(manager.addTab(isPrivate: true, ignoreLastAddedTab: true))
        defer { vm.popupPresenter.closeAll() }
        let webView = try #require(vm.webView)
        let coordinator = makeCoordinator(for: vm, in: manager)
        coordinator.attach(to: webView)
        defer {
            webView.navigationDelegate = nil
            webView.uiDelegate = nil
            withExtendedLifetime(coordinator) {}
        }

        vm.loadURL(pageURL)
        try await waitForPage(webView, at: pageURL)
        try await operation(webView, manager)
    }

    /// Builds the coordinator `WebView` would give this tab. Calling `attach(to:)` on it
    /// sets the delegates and adds the password manager and notification scripts and
    /// message handlers, the same as when the tab is shown on screen.
    private func makeCoordinator(for vm: WebViewModel, in manager: TabManager) -> ComfyPortal.WebView.Coordinator {
        WebView.Coordinator(
            onOpenLinkInNewTab: { _, _ in Issue.record("Unexpected tab navigation") },
            onOpenLinkInSplitView: { _ in Issue.record("Unexpected split navigation") },
            onFinishDownload: { _, _ in },
            onOpenUrl: { config in
                manager.addTab(isPrivate: vm.isPrivate, ignoreLastAddedTab: true, withConfiguration: config)?.webView
            },
            didJustNavigateTo: { _, _ in },
            didJustShiftClickOver: { _ in },
            returnToOriginalTabFromPictureInPicture: {},
            passwordManager: PasswordManager(),
            webDownloadManager: WebDownloadManager(),
            blockStatsStore: BlockStatsStore(),
            viewModel: vm
        )
    }

    /// Starts with a fresh tab list instead of restoring the user's session.
    private func makeManager() -> (TabManager, () -> Void) {
        let previous = getenv("UI_TESTING").map { String(cString: $0) }
        setenv("UI_TESTING", "1", 1)
        return (TabManager(), {
            if let previous { setenv("UI_TESTING", previous, 1) }
            else { unsetenv("UI_TESTING") }
        })
    }

    /// Clicks the element a JavaScript expression returns, so buttons inside
    /// shadow roots can be reached.
    ///
    /// Example: `click("document.getElementById('google-sign-in')", in: webView)`
    private func click(_ elementExpression: String, in webView: WKWebView) async throws {
        let exists = try await webView.evaluateJavaScript("!!(\(elementExpression))") as? Bool
        try #require(exists == true)
        _ = try await webView.evaluateJavaScript("(\(elementExpression)).click()")
    }

    /// Waits for the tab that the click opened to become the active tab.
    private func waitForNewActiveTab(in manager: TabManager, after tabCount: Int, besides webView: WKWebView) async throws -> WKWebView {
        try await waitForValue {
            guard manager.tabs.count == tabCount + 1,
                  let active = manager.activeTab?.webView,
                  active !== webView else { return nil }
            return active
        }
    }

    private func waitForPage(_ webView: WKWebView, at url: URL) async throws {
        let _: Bool = try await waitForValue {
            webView.url == url && !webView.isLoading ? true : nil
        }
    }

    /// Popups get their own `NSWindow` whose content view is the popup's web view. Tabs never do.
    private func popupWindow(at url: URL) -> WKWebView? {
        NSApplication.shared.windows.compactMap { $0.contentView as? WKWebView }
            .first { $0.url == url }
    }

    private func waitForPopup(at url: URL) async throws -> WKWebView {
        try await waitForValue {
            guard let popup = popupWindow(at: url), !popup.isLoading else { return nil }
            return popup
        }
    }

    private func pageText(in webView: WKWebView) async throws -> String {
        let body = try await webView.evaluateJavaScript("document.body.innerText") as? String
        return try #require(body).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Polls until `value` returns non-nil, for up to 30 seconds of wall-clock time.
    /// Runs under Xcode's debugger are several times slower than `xcodebuild`, so a
    /// short limit fails on slow machines. A passing check still returns right away.
    private func waitForValue<Value>(
        timeout: Duration = .seconds(30),
        _ value: () async throws -> Value?
    ) async throws -> Value {
        let deadline = ContinuousClock.now + timeout
        while ContinuousClock.now < deadline {
            if let result = try await value() { return result }
            try await Task.sleep(for: .milliseconds(100))
        }
        let result = try await value()
        return try #require(result)
    }
}
