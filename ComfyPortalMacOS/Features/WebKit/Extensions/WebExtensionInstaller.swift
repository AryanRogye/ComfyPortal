//
//  WebExtensionInstaller.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/24/26.
//

import Foundation
import LoggingCore
import AppKit

enum WebExtensionInstaller {

    /// Written next to the copied resources so the installed extension keeps
    /// the name and icon of the app it came from.
    ///
    /// Example `info.json`: `{ "appName": "Bitwarden", "bundleIdentifier": "com.bitwarden.desktop.safari", "imageFileName": "icon.png" }`
    /// `nonisolated` so `WebExtensionDiscovery` can decode it off the main thread.
    nonisolated struct InstalledExtensionInfo: Codable {
        let appName: String
        let bundleIdentifier: String
        let imageFileName: String
    }

    private static func isValidBundleIdentifier(_ identifier: String) -> Bool {
        !identifier.isEmpty && identifier != "." && identifier != ".."
            && identifier.utf8.allSatisfy {
                switch $0 {
                case 45, 46, 48...57, 65...90, 97...122: true // Hyphen, dot, digits, ASCII letters.
                default: false
                }
            }
    }

    /// Accepts only direct children of the managed directory and rejects symlink entries.
    private static func isManagedExtensionDirectory(_ candidate: URL, in directory: URL) -> Bool {
        guard candidate.isFileURL, directory.isFileURL,
              candidate.lastPathComponent.hasSuffix("-Extension"),
              candidate.deletingLastPathComponent().standardizedFileURL.resolvingSymlinksInPath().path
                == directory.standardizedFileURL.resolvingSymlinksInPath().path else {
            return false
        }
        return (try? FileManager.default.destinationOfSymbolicLink(atPath: candidate.path)) == nil
    }

    /// Removes the installed resources after confirming the folder belongs to this bundle ID.
    /// Uses the discovered install path so older app-name folders can still be removed.
    static func uninstallWebExtension(_ extensionToRemove: SafariExtension, for profile: BrowserProfile) -> Bool {
        uninstallWebExtension(extensionToRemove, in: WebExtensionDiscovery.installationDirectory(for: profile.name))
    }

    static func uninstallWebExtension(
        _ extensionToRemove: SafariExtension,
        in installationDirectory: URL = WebExtensionDiscovery.installationDirectory
    ) -> Bool {
        let fileManager = FileManager.default
        let installedURL = extensionToRemove.url.deletingLastPathComponent()

        guard isValidBundleIdentifier(extensionToRemove.bundleIdentifier),
              extensionToRemove.url.lastPathComponent == "Resources",
              isManagedExtensionDirectory(installedURL, in: installationDirectory),
              readInstalledInfo(in: installedURL)?.bundleIdentifier == extensionToRemove.bundleIdentifier else {
            return false
        }

        do {
            try fileManager.removeItem(at: installedURL)
            return true
        } catch {
            LoggingCore.shared.log(
                "Failed to uninstall \(installedURL.path): \(error.localizedDescription)",
                category: "WebExtensionInstaller"
            )
            return false
        }
    }

    nonisolated static func readInstalledInfo(in directory: URL) -> InstalledExtensionInfo? {
        guard let data = try? Data(contentsOf: directory.appendingPathComponent("info.json")) else {
            return nil
        }
        return try? JSONDecoder().decode(InstalledExtensionInfo.self, from: data)
    }

    static func installWebExtension(_ `extension`: SafariExtension, for profile: BrowserProfile) -> Bool {
        installWebExtension(`extension`, in: WebExtensionDiscovery.installationDirectory(for: profile.name))
    }

    static func installWebExtension(
        _ `extension`: SafariExtension,
        in installationDirectory: URL = WebExtensionDiscovery.installationDirectory
    ) -> Bool {
        guard isValidBundleIdentifier(`extension`.bundleIdentifier),
              doesEndInAppexAndInFolder(url: `extension`.url) else { return false }
        guard let resourcesFolder = resourcesFolder(for: `extension`.url) else { return false }
        return copyIntoApplicationSupport(
            resourcesFolder,
            named: `extension`.appName,
            bundleIdentifier: `extension`.bundleIdentifier,
            image: `extension`.image,
            in: installationDirectory
        )
    }

    /// Function returns true if the url ends in .appex and is a folder
    public static func doesEndInAppexAndInFolder(url: URL) -> Bool {
        guard url.pathExtension == "appex" else { return false }

        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    /// safari.appex/
    ///        Contents/
    ///             Info.plist
    ///             MacOS Native executable
    ///             Resources/ (Copy This)
    /// Returns nil if doesnt exist
    public static func resourcesFolder(for url: URL) -> URL? {
        let resourcesURL = url
            .appendingPathComponent("Contents", isDirectory: true)
            .appendingPathComponent("Resources", isDirectory: true)

        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: resourcesURL.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            return nil
        }

        return resourcesURL
    }

    /// Copies URL Into Application Support/ComfyPortal/<bundleIdentifier>-Extension
    /// Will contain a json file pointing to a appName and a NSImage location
    ///
    /// Layout for Bitwarden:
    ///
    ///     ~/Library/Application Support/ComfyPortal/com.bitwarden.desktop.safari-Extension/
    ///         Resources/   (copy of the appex's Contents/Resources, load this with WKWebExtension)
    ///         icon.png     (the `image` passed in)
    ///         info.json    (`InstalledExtensionInfo`)
    ///
    /// If `<bundleIdentifier>-Extension` already exists it is replaced,
    /// so installing the same extension again acts as an update.
    ///
    /// Returns false if any step fails. The half-copied `<bundleIdentifier>-Extension` folder is
    /// removed in that case so it is not left behind as a broken install.
    private static func copyIntoApplicationSupport(
        _ url: URL,
        named: String,
        bundleIdentifier: String,
        image: NSImage,
        in installationDirectory: URL
    ) -> Bool {
        let fileManager = FileManager.default
        let destinationURL = installationDirectory
            .appendingPathComponent("\(bundleIdentifier)-Extension", isDirectory: true)

        guard isManagedExtensionDirectory(destinationURL, in: installationDirectory) else { return false }

        var createdDestination = false
        do {
            if fileManager.fileExists(atPath: destinationURL.path) {
                guard readInstalledInfo(in: destinationURL)?.bundleIdentifier == bundleIdentifier else {
                    return false
                }
                try fileManager.removeItem(at: destinationURL)
            }
            try fileManager.createDirectory(at: installationDirectory, withIntermediateDirectories: true)
            try fileManager.createDirectory(at: destinationURL, withIntermediateDirectories: false)
            createdDestination = true

            try fileManager.copyItem(
                at: url,
                to: destinationURL.appendingPathComponent("Resources", isDirectory: true)
            )

            let info = InstalledExtensionInfo(
                appName: named,
                bundleIdentifier: bundleIdentifier,
                imageFileName: "icon.png"
            )

            if let tiffData = image.tiffRepresentation,
               let pngData = NSBitmapImageRep(data: tiffData)?.representation(using: .png, properties: [:]) {
                try pngData.write(
                    to: destinationURL.appendingPathComponent(info.imageFileName),
                    options: .atomic
                )
            }

            try JSONEncoder().encode(info).write(
                to: destinationURL.appendingPathComponent("info.json"),
                options: .atomic
            )
            return true
        } catch {
            LoggingCore.shared.log(
                "Failed to copy \(url.path) into \(destinationURL.path): \(error.localizedDescription)",
                category: "WebExtensionInstaller"
            )
            if createdDestination, isManagedExtensionDirectory(destinationURL, in: installationDirectory) {
                try? fileManager.removeItem(at: destinationURL)
            }
            return false
        }
    }
}
