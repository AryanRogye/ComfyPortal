// Standalone integration checks using isolated WebKit stores and synthetic
// cookies. Run with Tests/run-microsoft-session-tests.sh on macOS 14+.
import AppKit
import Foundation
import WebKit

@main
enum MicrosoftSessionTests {
    @MainActor
    static func main() async throws {
        _ = NSApplication.shared
        let now = Date.now
        let session = cookie("ESTSAUTH", domain: "login.microsoftonline.com")
        let outlook = cookie("OutlookSession", domain: ".outlook.office.com")
        let snapshot = try MicrosoftSessionSnapshot(cookies: [
            session, outlook,
            cookie("OtherSite", domain: "example.com"),
            cookie("Lookalike", domain: "login.microsoftonline.com.example.com"),
            cookie("Insecure", domain: "login.microsoftonline.com", secure: false),
            cookie("Persistent", domain: "login.microsoftonline.com", expires: now.addingTimeInterval(3600))
        ], now: now)
        let roundTrip = try JSONDecoder().decode(MicrosoftSessionSnapshot.self, from: JSONEncoder().encode(snapshot))
        let restored = try roundTrip.restoredCookies(now: now)
        check(Set(restored.map(\.name)) == ["ESTSAUTH", "OutlookSession"], "Only Microsoft session cookies are archived")
        check(restored.allSatisfy { $0.isSecure && $0.isHTTPOnly && $0.isSessionOnly && $0.expiresDate == nil }, "Cookie security and session attributes survive serialization")
        check(restored.first?.properties?[.sameSitePolicy] as? String == session.properties?[.sameSitePolicy] as? String, "SameSite is preserved")
        check(try roundTrip.restoredCookies(now: now.addingTimeInterval(86400)).isEmpty, "Dormant snapshots expire")
        check(try roundTrip.restoredCookies(now: now.addingTimeInterval(-1)).isEmpty, "Future-dated snapshots are ignored")

        let firstID = UUID()
        let secondID = UUID()
        let firstDataStore = WKWebsiteDataStore(forIdentifier: firstID)
        let secondDataStore = WKWebsiteDataStore(forIdentifier: secondID)
        let firstView = webView(firstDataStore)
        let secondView = webView(secondDataStore)
        var archive: Data?
        var reads = 0
        let first = MicrosoftSessionStore(dataStore: firstDataStore,
            readArchive: { reads += 1; return archive }, writeArchive: { archive = $0 })
        await first.prepareForNavigation()
        await firstDataStore.httpCookieStore.setCookie(session)
        await firstDataStore.httpCookieStore.setCookie(outlook)
        await first.saveSnapshot()
        for _ in 0..<100 where archive == nil {
            try await Task.sleep(for: .milliseconds(20))
        }
        check(archive != nil, "Live cookies are saved before process exit")

        // A fresh WebKit store models the next process, where session cookies
        // are missing but the archived snapshot survives.
        var restartArchive = archive
        let restarted = MicrosoftSessionStore(dataStore: secondDataStore,
            readArchive: { reads += 1; return restartArchive }, writeArchive: { restartArchive = $0 })
        async let tabOne: Void = restarted.prepareForNavigation()
        async let tabTwo: Void = restarted.prepareForNavigation()
        _ = await (tabOne, tabTwo)
        check(reads == 2, "Concurrent tabs share one restoration")
        let resumedCookies = await secondDataStore.httpCookieStore.allCookies()
        check(resumedCookies.contains { $0.name == "ESTSAUTH" }, "Session is restored before navigation is released")

        for cookie in resumedCookies { await secondDataStore.httpCookieStore.deleteCookie(cookie) }
        for _ in 0..<100 where restartArchive != nil {
            try await Task.sleep(for: .milliseconds(20))
        }
        check(restartArchive == nil, "Sign-out removes the saved session")
        await restarted.prepareForNavigation()
        check(await secondDataStore.httpCookieStore.allCookies().isEmpty, "Opening another tab does not replay a signed-out session")

        await secondDataStore.httpCookieStore.setCookie(session)
        await restarted.saveSnapshot()
        async let staleSave: Void = restarted.saveSnapshot()
        try await restarted.clearAllSiteData()
        _ = await staleSave
        check(restartArchive == nil, "Clear Data cannot be undone by an in-flight snapshot")
        check(await secondDataStore.httpCookieStore.allCookies().isEmpty, "Clear Data deletes WebKit cookies too")

        var privateArchiveTouched = false
        let privateStore = MicrosoftSessionStore(dataStore: .nonPersistent(),
            readArchive: { privateArchiveTouched = true; return archive },
            writeArchive: { _ in privateArchiveTouched = true })
        await privateStore.prepareForNavigation()
        await privateStore.saveSnapshot()
        check(!privateArchiveTouched, "Private browsing never reads or writes saved sessions")

        // Verify a fresh cookie wins over an older archived value.
        await secondDataStore.httpCookieStore.setCookie(cookie("ESTSAUTH", domain: "login.microsoftonline.com", value: "newer"))
        let currentWins = MicrosoftSessionStore(dataStore: secondDataStore,
            readArchive: { archive }, writeArchive: { _ in })
        await currentWins.prepareForNavigation()
        check(await secondDataStore.httpCookieStore.allCookies().first { $0.name == "ESTSAUTH" }?.value == "newer", "Restoration never overwrites a newer cookie")

        try await first.clearAllSiteData()
        try await restarted.clearAllSiteData()
        withExtendedLifetime([firstView, secondView]) {}
        print("All Microsoft session checks passed.")
    }

    @MainActor
    private static func webView(_ store: WKWebsiteDataStore) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = store
        return WKWebView(frame: .zero, configuration: configuration)
    }

    private static func cookie(_ name: String, domain: String, value: String = "synthetic-test-value", secure: Bool = true, expires: Date? = nil) -> HTTPCookie {
        var properties: [HTTPCookiePropertyKey: Any] = [
            .name: name, .value: value, .domain: domain, .path: "/",
            HTTPCookiePropertyKey("HttpOnly"): "TRUE", .sameSitePolicy: "Lax"
        ]
        if secure { properties[.secure] = "TRUE" }
        if let expires { properties[.expires] = expires }
        guard let cookie = HTTPCookie(properties: properties) else { fatalError("Invalid test fixture") }
        return cookie
    }

    private static func check(_ condition: Bool, _ message: String) {
        guard condition else { fatalError("FAIL: \(message)") }
        print("PASS: \(message)")
    }
}
