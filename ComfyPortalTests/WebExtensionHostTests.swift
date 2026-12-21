import AppKit
import Foundation
import Testing
import WebKit
@testable import ComfyPortal

@MainActor
struct WebExtensionHostTests {
    @Test func `Hosted extensions use the Safari extension origin`() async throws {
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
        #expect(other.baseURL.scheme == "safari-web-extension")
    }

    @Test func `Sibling extensions install independently alongside legacy installs`() async throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fileManager.removeItem(at: root) }

        let installs = root.appendingPathComponent("Installs")
        let legacy = installs.appendingPathComponent("Example-Extension")
        let plugins = root.appendingPathComponent("Example.app/Contents/PlugIns")
        let identifiers = ["com.example.first", "com.example.second"]
        for identifier in identifiers {
            let contents = plugins.appendingPathComponent("\(identifier).appex/Contents")
            try fileManager.createDirectory(
                at: contents.appendingPathComponent("Resources"),
                withIntermediateDirectories: true
            )
            let info: [String: Any] = [
                "CFBundleIdentifier": identifier,
                "NSExtension": ["NSExtensionPointIdentifier": "com.apple.Safari.web-extension"]
            ]
            try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
                .write(to: contents.appendingPathComponent("Info.plist"))
        }

        try fileManager.createDirectory(at: legacy, withIntermediateDirectories: true)
        let legacyInfo = WebExtensionInstaller.InstalledExtensionInfo(
            appName: "Example", bundleIdentifier: identifiers[0], imageFileName: "icon.png"
        )
        try JSONEncoder().encode(legacyInfo).write(to: legacy.appendingPathComponent("info.json"))

        let discovered = await WebExtensionDiscovery.discover(in: plugins, installationDirectory: installs)
        #expect(discovered.map(\.bundleIdentifier) == [identifiers[1]])
        let sibling = try #require(discovered.first)
        let unsafe = SafariExtension(
            appName: sibling.appName, bundleIdentifier: "../outside", url: sibling.url, image: sibling.image
        )
        #expect(!WebExtensionInstaller.installWebExtension(unsafe, in: installs))

        let destination = installs.appendingPathComponent("\(sibling.bundleIdentifier)-Extension")
        let outside = root.appendingPathComponent("Outside-Extension")
        try fileManager.createDirectory(at: outside, withIntermediateDirectories: true)
        let outsideInfo = WebExtensionInstaller.InstalledExtensionInfo(
            appName: sibling.appName, bundleIdentifier: sibling.bundleIdentifier, imageFileName: "icon.png"
        )
        try JSONEncoder().encode(outsideInfo).write(to: outside.appendingPathComponent("info.json"))
        let outsideExtension = SafariExtension(
            appName: sibling.appName, bundleIdentifier: sibling.bundleIdentifier,
            url: outside.appendingPathComponent("Resources"), image: sibling.image
        )
        #expect(!WebExtensionInstaller.uninstallWebExtension(outsideExtension, in: installs))

        try fileManager.createSymbolicLink(at: destination, withDestinationURL: outside)
        let linkedExtension = SafariExtension(
            appName: sibling.appName, bundleIdentifier: sibling.bundleIdentifier,
            url: destination.appendingPathComponent("Resources"), image: sibling.image
        )
        #expect(!WebExtensionInstaller.installWebExtension(sibling, in: installs))
        #expect(!WebExtensionInstaller.uninstallWebExtension(linkedExtension, in: installs))
        #expect(try fileManager.destinationOfSymbolicLink(atPath: destination.path) == outside.path)
        try fileManager.removeItem(at: destination)

        try #require(WebExtensionInstaller.installWebExtension(sibling, in: installs))

        try #require(WebExtensionInstaller.installWebExtension(sibling, in: installs))

        let installed = await WebExtensionDiscovery.installedExtensions(in: installs)
        #expect(Set(installed.map(\.bundleIdentifier)) == Set(identifiers))
        #expect(installed.first { $0.bundleIdentifier == identifiers[1] }?
            .url.deletingLastPathComponent().lastPathComponent == "com.example.second-Extension")

        let legacyExtension = try #require(installed.first { $0.bundleIdentifier == identifiers[0] })
        try #require(WebExtensionInstaller.uninstallWebExtension(legacyExtension, in: installs))
        let remaining = await WebExtensionDiscovery.installedExtensions(in: installs)
        #expect(remaining.map(\.bundleIdentifier) == [identifiers[1]])
    }

    @Test func `Installed extension discovery uses the selected profile directory`() async throws {
        let firstName = UUID().uuidString
        let secondName = UUID().uuidString
        let firstDirectory = WebExtensionDiscovery.installationDirectory(for: firstName)
        let secondDirectory = WebExtensionDiscovery.installationDirectory(for: secondName)
        defer {
            try? FileManager.default.removeItem(at: firstDirectory.deletingLastPathComponent())
            try? FileManager.default.removeItem(at: secondDirectory.deletingLastPathComponent())
        }

        let firstExtension = firstDirectory.appendingPathComponent("com.example.first-Extension")
        let secondExtension = secondDirectory.appendingPathComponent("com.example.second-Extension")
        for (directory, identifier) in [(firstExtension, "com.example.first"), (secondExtension, "com.example.second")] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let info = WebExtensionInstaller.InstalledExtensionInfo(
                appName: "Example", bundleIdentifier: identifier, imageFileName: "icon.png"
            )
            try JSONEncoder().encode(info).write(to: directory.appendingPathComponent("info.json"))
        }

        let first = await WebExtensionDiscovery.installedExtensions(for: firstName)
        let second = await WebExtensionDiscovery.installedExtensions(for: secondName)
        #expect(first.map(\.bundleIdentifier) == ["com.example.first"])
        #expect(second.map(\.bundleIdentifier) == ["com.example.second"])
        #expect(WebExtensionDiscovery.installationDirectory(for: "Default") == WebExtensionDiscovery.installationDirectory)
        #expect(WebExtensionDiscovery.installationDirectory == URL.applicationSupportDirectory
            .appendingPathComponent("ComfyPortal/Profiles/Default-Profile/Extensions", isDirectory: true))
    }

    @Test func `Installing and uninstalling the same extension is independent across profiles`() async throws {
        let firstProfile = BrowserProfile(id: UUID(), name: UUID().uuidString, isDefault: false)
        let secondProfile = BrowserProfile(id: UUID(), name: UUID().uuidString, isDefault: false)
        let firstDirectory = WebExtensionDiscovery.installationDirectory(for: firstProfile.name)
        let secondDirectory = WebExtensionDiscovery.installationDirectory(for: secondProfile.name)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {
            try? FileManager.default.removeItem(at: root)
            try? FileManager.default.removeItem(at: firstDirectory.deletingLastPathComponent())
            try? FileManager.default.removeItem(at: secondDirectory.deletingLastPathComponent())
        }

        let appex = root.appendingPathComponent("Example.appex")
        let resources = appex.appendingPathComponent("Contents/Resources")
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        let safariExtension = SafariExtension(
            appName: "Example", bundleIdentifier: "com.example.profile-test", url: appex,
            image: NSImage(size: NSSize(width: 16, height: 16))
        )

        try #require(WebExtensionInstaller.installWebExtension(safariExtension, for: firstProfile))
        try #require(WebExtensionInstaller.installWebExtension(safariExtension, for: secondProfile))

        let first = try #require(await WebExtensionDiscovery.installedExtensions(for: firstProfile.name).first)
        let second = try #require(await WebExtensionDiscovery.installedExtensions(for: secondProfile.name).first)
        #expect(first.bundleIdentifier == second.bundleIdentifier)
        #expect(first.url != second.url)
        #expect(!WebExtensionInstaller.uninstallWebExtension(first, for: secondProfile))
        #expect(WebExtensionInstaller.uninstallWebExtension(first, for: firstProfile))

        let remainingFirst = await WebExtensionDiscovery.installedExtensions(for: firstProfile.name)
        let remainingSecond = await WebExtensionDiscovery.installedExtensions(for: secondProfile.name)
        #expect(remainingFirst.isEmpty)
        #expect(remainingSecond.map(\.bundleIdentifier) == [safariExtension.bundleIdentifier])
    }

    @Test func `Native message retry loop backs off up to ten seconds`() {
        var backoff = NativeMessageBackoff()
        var now = ContinuousClock.now
        var delays: [Duration] = []
        for _ in 0..<10 {
            let delay = backoff.delayBeforeFailing(for: "com.example.looping", at: now)
            delays.append(delay)
            // A retry loop sends the next message as soon as the last one fails.
            now += delay + .milliseconds(1)
        }
        #expect(delays == [
            .zero, .zero, .zero,
            .milliseconds(500), .seconds(1), .seconds(2), .seconds(4), .seconds(8),
            .seconds(10), .seconds(10)
        ])
    }

    @Test func `Native message backoff is per extension and resets after a quiet period`() {
        var backoff = NativeMessageBackoff()
        let start = ContinuousClock.now
        for offset in 0..<5 {
            _ = backoff.delayBeforeFailing(for: "com.example.noisy", at: start + .milliseconds(offset))
        }
        #expect(backoff.delayBeforeFailing(for: "com.example.noisy", at: start + .milliseconds(10)) == .seconds(2))
        #expect(backoff.delayBeforeFailing(for: "com.example.quiet", at: start + .milliseconds(10)) == .zero)
        #expect(backoff.delayBeforeFailing(for: "com.example.noisy", at: start + .seconds(45)) == .zero)
    }
}
