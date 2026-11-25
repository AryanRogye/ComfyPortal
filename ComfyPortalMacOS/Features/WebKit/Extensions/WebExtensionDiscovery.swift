//
//  WebExtensionDiscovery.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/24/26.
//

import Foundation
import AppKit
import UniformTypeIdentifiers

/// `nonisolated` so the folder walk does not inherit the target's default `MainActor` isolation.
nonisolated enum WebExtensionDiscovery: Sendable {
    @concurrent
    static func installedExtensions() async -> sending [SafariExtension] {
        return findAllExtensionsInApplicationsSupport()
    }

    /// Walks `url` on a background thread so large folders like `/Applications`
    /// do not block the UI.
    @concurrent
    static func discover(in url: URL) async -> sending [SafariExtension] {
        return findAllAppexDirectory(in: url)
    }
}

// MARK: - Helpers
nonisolated extension WebExtensionDiscovery {
    /// returns true if it does contain com.apple.Safari.web-extension
    ///
    /// Reads the `.appex`'s `Contents/Info.plist` and checks
    /// `NSExtension > NSExtensionPointIdentifier`.
    /// Example: a uBlock appex has `com.apple.Safari.web-extension`, while a
    /// Share or Widget appex has something like `com.apple.share-services`.
    private static func doesContainSafariWebExtension(for url: URL) -> Bool {
        guard let infoDictionary = Bundle(url: url)?.infoDictionary,
              let extensionDictionary = infoDictionary["NSExtension"] as? [String: Any],
              let extensionPointIdentifier = extensionDictionary["NSExtensionPointIdentifier"] as? String else {
            return false
        }

        return extensionPointIdentifier == "com.apple.Safari.web-extension"
    }
}

nonisolated extension WebExtensionDiscovery {

    /// Reads every extension installed by `WebExtensionInstaller`.
    ///
    /// Looks for folders like `Application Support/ComfyPortal/Bitwarden-Extension/`
    /// that contain an `info.json`. The returned `url` is that folder's `Resources/`,
    /// which is what gets loaded with `WKWebExtension(resourceBaseURL:)`.
    /// Folders without a readable `info.json` are skipped.
    private static func findAllExtensionsInApplicationsSupport() -> [SafariExtension] {
        let comfyPortalURL = URL.applicationSupportDirectory
            .appendingPathComponent("ComfyPortal", isDirectory: true)

        guard let folderURLs = try? FileManager.default.contentsOfDirectory(
            at: comfyPortalURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var safariExtensions: [SafariExtension] = []

        for folderURL in folderURLs where folderURL.lastPathComponent.hasSuffix("-Extension") {
            guard let infoData = try? Data(contentsOf: folderURL.appendingPathComponent("info.json")),
                  let info = try? JSONDecoder().decode(WebExtensionInstaller.InstalledExtensionInfo.self, from: infoData) else {
                continue
            }

            let resourcesURL = folderURL.appendingPathComponent("Resources", isDirectory: true)

            /// Falls back to the generic extension icon if `icon.png` failed to save during install.
            let image = NSImage(contentsOf: folderURL.appendingPathComponent(info.imageFileName))
                ?? NSWorkspace.shared.icon(for: .applicationExtension)

            safariExtensions.append(
                SafariExtension(
                    appName: info.appName,
                    bundleIdentifier: info.bundleIdentifier,
                    url: resourcesURL,
                    image: image
                )
            )
        }

        return safariExtensions.sorted { $0.appName.localizedStandardCompare($1.appName) == .orderedAscending }
    }

    /// Recursively walks `url` and returns every Safari web extension `.appex` bundle found inside it.
    /// Once an `.appex` is found, its contents are not searched further.
    ///
    /// Example: passing `/Applications` returns URLs like
    /// `/Applications/Foo.app/Contents/PlugIns/Foo Extension.appex`.
    private static func findAllAppexDirectory(in url: URL) -> [SafariExtension] {
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles],
            errorHandler: { _, _ in true }
        ) else {
            return []
        }

        var safariExtensions: [SafariExtension] = []

        for case let fileURL as URL in enumerator {
            guard fileURL.pathExtension == "appex" else { continue }

            let isDirectory = (try? fileURL.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            guard isDirectory else { continue }

            enumerator.skipDescendants()

            guard doesContainSafariWebExtension(for: fileURL),
                  let bundleIdentifier = Bundle(url: fileURL)?.bundleIdentifier else { continue }

            /// The `.appex` icon and name are usually generic, so prefer the app that ships it.
            /// Example: `/Applications/Foo.app/Contents/PlugIns/Foo Extension.appex` uses `Foo.app`'s icon and name.
            /// Falls back to the `.appex` itself when it is not inside an `.app`.
            var appURL = fileURL
            var parentURL = fileURL.deletingLastPathComponent()
            while parentURL.pathComponents.count > 1 {
                if parentURL.pathExtension == "app" {
                    appURL = parentURL
                    break
                }
                parentURL = parentURL.deletingLastPathComponent()
            }

            let appInfoDictionary = Bundle(url: appURL)?.infoDictionary
            let appName = appInfoDictionary?["CFBundleDisplayName"] as? String
                ?? appInfoDictionary?["CFBundleName"] as? String
                ?? appURL.deletingPathExtension().lastPathComponent

            /// Skip extensions already installed by `WebExtensionInstaller`, which saves them as
            /// `Application Support/ComfyPortal/<appName>-Extension/info.json`.
            /// Example: if `Bitwarden-Extension/info.json` exists, Bitwarden's appex is not returned.
            let installedInfoURL = URL.applicationSupportDirectory
                .appendingPathComponent("ComfyPortal", isDirectory: true)
                .appendingPathComponent("\(appName)-Extension", isDirectory: true)
                .appendingPathComponent("info.json")
            if FileManager.default.fileExists(atPath: installedInfoURL.path) { continue }

            safariExtensions.append(
                SafariExtension(
                    appName: appName,
                    bundleIdentifier: bundleIdentifier,
                    url: fileURL,
                    image: NSWorkspace.shared.icon(forFile: appURL.path)
                )
            )
        }

        return safariExtensions
    }
}
