//
//  LocalHostTabTests.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/20/26.
//

import Testing
@testable import ComfyPortal
import AppKit
import WebKit
import Hummingbird

@Suite(.serialized)
@MainActor
struct LocalHostTabTests {
    private let port = 8765

    private var url: URL {
        URL(string: "http://127.0.0.1:\(port)")!
    }

    private func makeServer() -> Application<RouterResponder<BasicRequestContext>> {
        let router = Router()

        router.get("/") { _, _ in
            Response(
                status: .ok,
                headers: [.contentType: "text/html; charset=utf-8"],
                body: .init(
                    byteBuffer: ByteBuffer(string: """
            <!DOCTYPE html>
            <html>
            <head><title>ComfyPortal Test</title></head>
            <body>
                <h1>Hello from Swift Testing!</h1>
                <script>window.testValue = 42;</script>
            </body>
            </html>
            """)
                )
            )
        }

        router.get("/new-window-form") { _, _ in
            Response(
                status: .ok,
                headers: [.contentType: "text/html; charset=utf-8"],
                body: .init(byteBuffer: ByteBuffer(string: """
                    <form id="login" method="post" action="/new-window-form/result" target="_blank">
                        <input type="hidden" name="token" value="test-token">
                    </form>
                    <button id="post" onclick="document.getElementById('login').submit()">Start</button>
                    <form method="get" action="/new-window-form/result" target="_blank">
                        <input type="hidden" name="token" value="get-token">
                        <button id="get" type="submit">GET</button>
                    </form>
                    <form method="post" action="/new-window-form/redirect" target="_blank">
                        <input type="hidden" name="token" value="redirect-token">
                        <button id="post-redirect" type="submit">Redirect POST</button>
                    </form>
                    <a id="blank-link" href="/new-window-form/result?token=link" target="_blank">Link</a>
                    <button id="scripted" onclick="window.scriptedWindow = window.open('/new-window-form/result?token=scripted', '_blank')">Open</button>
                    <button id="sso" onclick="startSignIn()">Sign in</button>
                    <button id="sso-direct" onclick="window.signInWindowOpened = !!window.open('http://localhost:' + location.port + '/new-window-form/authorize', 'sign-in', 'width=500,height=500')">Direct sign in</button>
                    <a id="download" href="/new-window-form/download" download="navigation-test.txt">Download</a>
                    <a id="download-redirect" href="/new-window-form/download-redirect">Redirect to attachment</a>
                    <script>
                        window.addEventListener('message', event => {
                            if (event.origin === 'http://localhost:' + location.port) {
                                window.signInResult = event.data;
                            }
                        });
                        function startSignIn() {
                            const popup = window.open('about:blank', 'sign-in', 'width=500,height=500');
                            window.signInWindowOpened = !!popup;
                            if (popup) {
                                popup.location = 'http://localhost:' + location.port + '/new-window-form/authorize';
                            }
                        }
                    </script>
                    """))
            )
        }

        router.get("/new-window-form/result") { request, _ in
            Response(
                status: .ok,
                headers: [.contentType: "text/plain; charset=utf-8"],
                body: .init(byteBuffer: ByteBuffer(string: request.uri.query ?? ""))
            )
        }

        router.post("/new-window-form/result") { request, _ in
            let body = try await request.body.collect(upTo: 1024)
            return Response(
                status: .ok,
                headers: [.contentType: "text/plain; charset=utf-8"],
                body: .init(byteBuffer: body)
            )
        }

        router.post("/new-window-form/redirect") { _, _ in
            Response(status: .temporaryRedirect, headers: [.location: "/new-window-form/result"])
        }

        router.get("/new-window-form/authorize") { _, _ in
            Response(status: .found, headers: [.location: "/new-window-form/callback"])
        }

        router.get("/new-window-form/callback") { _, _ in
            Response(
                status: .ok,
                headers: [.contentType: "text/html; charset=utf-8"],
                body: .init(byteBuffer: ByteBuffer(string: """
                    <script>
                        if (window.opener) {
                            window.opener.postMessage('signed-in', 'http://127.0.0.1:' + location.port);
                            window.close();
                        }
                    </script>
                    """))
            )
        }

        router.get("/new-window-form/download") { _, _ in
            Response(
                status: .ok,
                headers: [
                    .contentType: "text/plain; charset=utf-8",
                    .contentDisposition: "attachment; filename=navigation-test.txt"
                ],
                body: .init(byteBuffer: ByteBuffer(string: "navigation download"))
            )
        }

        router.get("/new-window-form/download-redirect") { _, _ in
            Response(status: .found, headers: [.location: "/new-window-form/download"])
        }

        return Application(
            router: router,
            configuration: .init(
                address: .hostname("127.0.0.1", port: port)
            )
        )
    }

    @Test
    func submittingFormToNewWindowPreservesPostBody() async throws {
        try await withNavigationPage { webView, manager, _ in
            let tabCount = manager.tabs.count
            try await click("post", in: webView)
            let newTab = try await waitForNewTab(in: manager, after: tabCount, besides: webView)
            try await waitForPage(newTab, at: resultURL())
            let body = try await pageText(in: newTab)
            #expect(body == "token=test-token")
            #expect(webView.url == navigationURL)
        }
    }

    @Test
    func submittingGETFormToNewWindowPreservesQuery() async throws {
        try await withNavigationPage { webView, manager, _ in
            let tabCount = manager.tabs.count
            try await click("get", in: webView)
            let newTab = try await waitForNewTab(in: manager, after: tabCount, besides: webView)
            try await waitForPage(newTab, at: resultURL(token: "get-token"))
            let body = try await pageText(in: newTab)
            #expect(body == "token=get-token")
            #expect(webView.url == navigationURL)
        }
    }

    @Test
    func redirectingPOSTFormToNewWindowPreservesPostBody() async throws {
        try await withNavigationPage { webView, manager, _ in
            let tabCount = manager.tabs.count
            try await click("post-redirect", in: webView)
            let newTab = try await waitForNewTab(in: manager, after: tabCount, besides: webView)
            try await waitForPage(newTab, at: resultURL())
            let body = try await pageText(in: newTab)
            #expect(body == "token=redirect-token")
            #expect(webView.url == navigationURL)
        }
    }

    @Test
    func targetBlankLinkLoadsInOriginatingTab() async throws {
        try await withNavigationPage { webView, manager, _ in
            let tabCount = manager.tabs.count
            try await click("blank-link", in: webView)
            try await waitForPage(webView, at: resultURL(token: "link"))
            let body = try await pageText(in: webView)
            #expect(body == "token=link")
            #expect(manager.tabs.count == tabCount)
        }
    }

    @Test
    func scriptedWindowOpenCreatesTabAndPreservesDestination() async throws {
        try await withNavigationPage { webView, manager, _ in
            let tabCount = manager.tabs.count
            try await click("scripted", in: webView)
            let newWebView = try await waitForNewTab(in: manager, after: tabCount, besides: webView)
            try await waitForPage(newWebView, at: resultURL(token: "scripted"))
            let body = try await pageText(in: newWebView)
            #expect(body == "token=scripted")
            #expect(webView.url == navigationURL)

            let returnedWindow = try await webView.evaluateJavaScript("!!window.scriptedWindow") as? Bool
            let hasOpener = try await newWebView.evaluateJavaScript("window.opener !== null") as? Bool
            #expect(returnedWindow == true && hasOpener == true)
        }
    }

    @Test(arguments: ["sso", "sso-direct"])
    func crossOriginSignInPopupRedirectsAndMessagesItsOpener(buttonID: String) async throws {
        try await withNavigationPage { webView, _, _ in
            try await click(buttonID, in: webView)
            let opened = try await webView.evaluateJavaScript("window.signInWindowOpened") as? Bool
            #expect(opened == true)
            let message: String = try await waitForValue {
                try await webView.evaluateJavaScript("window.signInResult ?? null") as? String
            }
            #expect(message == "signed-in")
            #expect(webView.url == navigationURL)
        }
    }

    @Test(arguments: ["download", "download-redirect"])
    func downloadingAttachmentSavesOriginalBytes(linkID: String) async throws {
        try await withNavigationPage { webView, _, downloadManager in
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let previous = UserDefaults.standard.object(forKey: WebDownloadManager.downloadKey)
            defer {
                UserDefaults.standard.set(previous, forKey: WebDownloadManager.downloadKey)
                try? FileManager.default.removeItem(at: directory)
            }
            downloadManager.storeURL(directory)

            try await click(linkID, in: webView)
            let downloaded = try await waitForValue { downloadManager.sessionDownloads.first }
            #expect(downloaded == directory.appendingPathComponent("navigation-test.txt"))
            let contents = try String(contentsOf: downloaded, encoding: .utf8)
            #expect(contents == "navigation download")
            #expect(downloadManager.activeDownloads.isEmpty)
            #expect(webView.url == navigationURL)
        }
    }

    private var navigationURL: URL {
        url.appendingPathComponent("new-window-form")
    }

    private func resultURL(token: String? = nil) -> URL {
        let result = navigationURL.appendingPathComponent("result")
        guard let token else { return result }
        return result.appending(queryItems: [URLQueryItem(name: "token", value: token)])
    }

    /// Runs a real browser coordinator against the local navigation fixture in a fresh session.
    private func withNavigationPage(
        _ operation: (WKWebView, TabManager, WebDownloadManager) async throws -> Void
    ) async throws {
        let serverTask = try await makeLocalHostWebsite()
        do {
            try await runNavigationPage(operation)
        } catch {
            serverTask.cancel()
            _ = await serverTask.result
            throw error
        }
        serverTask.cancel()
        _ = await serverTask.result
    }

    private func runNavigationPage(
        _ operation: (WKWebView, TabManager, WebDownloadManager) async throws -> Void
    ) async throws {
        let _: Bool = try await waitForValue {
            guard let (_, response) = try? await URLSession.shared.data(from: navigationURL),
                  (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return true
        }

        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }
        let vm = try #require(manager.addTab(isPrivate: true, ignoreLastAddedTab: true))
        defer { vm.popupPresenter.closeAll() }
        let webView = try #require(vm.webView)
        let downloadManager = WebDownloadManager()
        let coordinator = WebView.Coordinator(
            onOpenLinkInNewTab: { _, _ in Issue.record("Unexpected tab navigation") },
            onOpenLinkInSplitView: { _ in Issue.record("Unexpected split navigation") },
            onFinishDownload: { _, _ in },
            onOpenUrl: { config in
                return manager.addTab(isPrivate: vm.isPrivate, ignoreLastAddedTab: true, withConfiguration: config)?.webView
            },
            didJustNavigateTo: { _, _ in },
            didJustShiftClickOver: { _ in },
            returnToOriginalTabFromPictureInPicture: {},
            passwordManager: PasswordManager(),
            webDownloadManager: downloadManager,
            blockStatsStore: BlockStatsStore(),
            viewModel: vm
        )
        webView.navigationDelegate = coordinator
        webView.uiDelegate = coordinator
        defer {
            webView.navigationDelegate = nil
            webView.uiDelegate = nil
            withExtendedLifetime(coordinator) {}
        }
        vm.loadURL(navigationURL)
        try await waitForPage(webView, at: navigationURL)
        try await operation(webView, manager, downloadManager)
    }

    private func click(_ elementID: String, in webView: WKWebView) async throws {
        let exists = try await webView.evaluateJavaScript("!!document.getElementById('\(elementID)')") as? Bool
        try #require(exists == true)
        _ = try await webView.evaluateJavaScript("document.getElementById('\(elementID)').click()")
    }

    private func waitForPage(_ webView: WKWebView, at url: URL) async throws {
        let _: Bool = try await waitForValue {
            webView.url == url && !webView.isLoading ? true : nil
        }
    }

    /// Waits for the tab a click opened to become the active tab.
    /// New-window requests without popup window features open as tabs.
    private func waitForNewTab(in manager: TabManager, after tabCount: Int, besides webView: WKWebView) async throws -> WKWebView {
        try await waitForValue {
            guard manager.tabs.count == tabCount + 1,
                  let active = manager.activeTab?.webView,
                  active !== webView else { return nil }
            return active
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

    private func makeLocalHostWebsite() async throws -> Task<Void, Error> {
        let server = makeServer()

        return Task {
            try await server.runService()
        }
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

    @Test
    func testTabAtLocalhost() async throws {

        let serverTask = try await makeLocalHostWebsite()
        defer {
            serverTask.cancel()
        }


        // Wait until the HTTP server is actually ready.
        var ready = false

        for _ in 0..<50 {
            if let (_, response) = try? await URLSession.shared.data(from: url),
               let http = response as? HTTPURLResponse,
               http.statusCode == 200 {
                ready = true
                break
            }

            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(ready)
        guard ready else { return }

        let (manager, restoreEnvironment) = makeManager()
        defer { manager.tabExpiration.stop(); restoreEnvironment() }

        var openedTab: (any Tab)? = nil
        let vm = try #require(manager.addTab(switchTo: true, ignoreLastAddedTab: true) { tab in
            openedTab = tab
        })
        #expect(openedTab != nil)

        vm.loadURL(url)
        let webView = try #require(vm.webView)

        // Poll (instead of busy-waiting) so the main actor can run the WebKit load.
        var loaded = false
        for _ in 0..<100 {
            if webView.url?.host == "127.0.0.1" && !webView.isLoading {
                loaded = true
                break
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(loaded)
        guard loaded else { return }

        print("============START============")
        let result = try await webView.evaluateJavaScript("""
        JSON.stringify({
            url: location.href,
            readyState: document.readyState,
            contentType: document.contentType,
            html: document.documentElement?.outerHTML,
            body: document.body?.innerText
        })
        """)

        print("DOCUMENT:", result ?? "nil")
        print("WEBVIEW URL:", webView.url as Any)
        print("LOADING:", webView.isLoading)

        // Ask the page directly so this doesn't depend on ComfyPortal's injected scripts.
        let title = try await webView.evaluateJavaScript("document.title") as? String
        #expect(title == "ComfyPortal Test")

        let testValue = try await webView.evaluateJavaScript("window.testValue") as? Int
        #expect(testValue == 42)

        let heading = try await webView.evaluateJavaScript("document.querySelector('h1').textContent") as? String
        #expect(heading == "Hello from Swift Testing!")

        let result2 = try await webView.evaluateJavaScript("""
        ({
            url: location.href,
            contentType: document.contentType,
            readyState: document.readyState,
            html: document.documentElement.outerHTML.slice(0, 1000)
        })
        """)

        print(result2)
        print("============END============")
    }

    @Test
    func testLocalhost() async throws {

        let serverTask = try await makeLocalHostWebsite()
        defer {
            serverTask.cancel()
        }


        // Wait until the HTTP server is actually ready.
        var ready = false

        for _ in 0..<50 {
            if let (_, response) = try? await URLSession.shared.data(from: url),
               let http = response as? HTTPURLResponse,
               http.statusCode == 200 {
                ready = true
                break
            }

            try await Task.sleep(for: .milliseconds(100))
        }

        #expect(ready)

        guard ready else { return }

        let (data, _) = try await URLSession.shared.data(from: url)
        let html = String(decoding: data, as: UTF8.self)

        #expect(html.contains("Hello from Swift Testing!"))
    }
}
