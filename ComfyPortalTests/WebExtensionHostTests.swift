import Foundation
import Testing
import WebKit
@testable import ComfyPortal

@MainActor
struct WebExtensionHostTests {
    @Test func `Only Bitwarden uses the Safari extension origin`() async throws {
        let resources = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: resources) }

        let manifest = """
            {"manifest_version": 2, "name": "Test Extension", "version": "1.0"}
            """
        try Data(manifest.utf8).write(to: resources.appendingPathComponent("manifest.json"))
        let webExtension = try await WKWebExtension(resourceBaseURL: resources)

        let bundleIdentifier = "com.bitwarden.desktop.safari"
        let bitwarden = WebExtensionHost.makeContext(for: webExtension, bundleIdentifier: bundleIdentifier)
        #expect(bitwarden.uniqueIdentifier == bundleIdentifier)
        #expect(bitwarden.baseURL.scheme == "safari-web-extension")
        let host = try #require(bitwarden.baseURL.host)
        #expect(UUID(uuidString: host) != nil)

        let other = WebExtensionHost.makeContext(for: webExtension, bundleIdentifier: "com.example.safari")
        #expect(other.uniqueIdentifier == "com.example.safari")
        #expect(other.baseURL.scheme == "webkit-extension")
    }
}
