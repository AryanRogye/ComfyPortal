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
    static let installationDirectory = URL.applicationSupportDirectory
        .appendingPathComponent("ComfyPortal", isDirectory: true)

    /// Existing extension installs belong to the Default profile.
    static func installationDirectory(for profileName: String) -> URL {
        guard profileName != "Default" else { return installationDirectory }

        let folderName = profileName.replacingOccurrences(of: "%", with: "%25")
            .replacingOccurrences(of: "/", with: "%2F")

        return installationDirectory
            .appendingPathComponent("Profiles", isDirectory: true)
            .appendingPathComponent("\(folderName)-Profile", isDirectory: true)
            .appendingPathComponent("Extensions", isDirectory: true)
    }

    @concurrent
    static func installedExtensions(for profileName: String) async -> sending [SafariExtension] {
        return findAllExtensionsInApplicationsSupport(in: installationDirectory(for: profileName))
    }

    @concurrent
    static func installedExtensions(in directory: URL = installationDirectory) async -> sending [SafariExtension] {
        return findAllExtensionsInApplicationsSupport(in: directory)
    }

    /// Walks `url` on a background thread so large folders like `/Applications`
    /// do not block the UI.
    @concurrent
    static func discover(
        in url: URL,
        installationDirectory: URL = WebExtensionDiscovery.installationDirectory
    ) async -> sending [SafariExtension] {
        let installedBundleIdentifiers = Set(installedExtensionFolders(in: installationDirectory).map { $0.info.bundleIdentifier })
        return findAllAppexDirectory(in: url, excluding: installedBundleIdentifiers)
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

    /// Reads install metadata from both bundle-ID and legacy app-name folders.
    private static func installedExtensionFolders(
        in directory: URL
    ) -> [(url: URL, info: WebExtensionInstaller.InstalledExtensionInfo)] {
        let folders = (try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )) ?? []

        return folders.compactMap { folder in
            guard folder.lastPathComponent.hasSuffix("-Extension"),
                  let info = WebExtensionInstaller.readInstalledInfo(in: folder) else {
                return nil
            }
            return (folder, info)
        }
    }

    /// Returns installed extensions with URLs pointing to their copied Resources directories.
    private static func findAllExtensionsInApplicationsSupport(in directory: URL) -> [SafariExtension] {
        var safariExtensions: [SafariExtension] = []

        for (folderURL, info) in installedExtensionFolders(in: directory) {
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
    private static func findAllAppexDirectory(
        in url: URL,
        excluding installedBundleIdentifiers: Set<String>
    ) -> [SafariExtension] {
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
                  let bundleIdentifier = Bundle(url: fileURL)?.bundleIdentifier,
                  !installedBundleIdentifiers.contains(bundleIdentifier) else { continue }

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
