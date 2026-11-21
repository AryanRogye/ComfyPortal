//
//  LocalHostTabTests.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/20/26.
//

import Testing
@testable import ComfyPortal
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

        return Application(
            router: router,
            configuration: .init(
                address: .hostname("127.0.0.1", port: port)
            )
        )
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
