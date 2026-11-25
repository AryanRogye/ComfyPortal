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

    /// Deletes `Application Support/ComfyPortal/<appName>-Extension/`, the folder
    /// `copyIntoApplicationSupport` created for this extension.
    ///
    /// Uses `appName` instead of `url`, so this works for both an installed extension
    /// (`url` is `.../Bitwarden-Extension/Resources`) and a discovered one (`url` is the `.appex`).
    /// Returns false if the extension is not installed or the folder could not be removed.
    static func uninstallWebExtension(
        _ `extension`: SafariExtension
    ) -> Bool {
        let fileManager = FileManager.default
        let installedURL = URL.applicationSupportDirectory
            .appendingPathComponent("ComfyPortal", isDirectory: true)
            .appendingPathComponent("\(`extension`.appName)-Extension", isDirectory: true)

        guard fileManager.fileExists(atPath: installedURL.path) else { return false }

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

    static func installWebExtension(
        _ `extension`: SafariExtension
    ) -> Bool {
        guard doesEndInAppexAndInFolder(url: `extension`.url) else { return false }
        guard let resourcesFolder = resourcesFolder(for: `extension`.url) else { return false }
        return copyIntoApplicationSupport(
            resourcesFolder,
            named: `extension`.appName,
            bundleIdentifier: `extension`.bundleIdentifier,
            image: `extension`.image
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

    /// Copies URL Into Application Support/ComfyPortal/Name-Extension
    /// Will contain a json file pointing to a appName and a NSImage location
    ///
    /// Layout for `named: "Bitwarden"`:
    ///
    ///     ~/Library/Application Support/ComfyPortal/Bitwarden-Extension/
    ///         Resources/   (copy of the appex's Contents/Resources, load this with WKWebExtension)
    ///         icon.png     (the `image` passed in)
    ///         info.json    (`InstalledExtensionInfo`)
    ///
    /// If `Name-Extension` already exists it is replaced,
    /// so installing the same extension again acts as an update.
    ///
    /// Returns false if any step fails. The half-copied `Name-Extension` folder is
    /// removed in that case so it is not left behind as a broken install.
    public static func copyIntoApplicationSupport(
        _ url: URL,
        named: String,
        bundleIdentifier: String,
        image: NSImage
    ) -> Bool {
        let fileManager = FileManager.default
        let destinationURL = URL.applicationSupportDirectory
            .appendingPathComponent("ComfyPortal", isDirectory: true)
            .appendingPathComponent("\(named)-Extension", isDirectory: true)

        do {
            if fileManager.fileExists(atPath: destinationURL.path) {
                try fileManager.removeItem(at: destinationURL)
            }
            try fileManager.createDirectory(at: destinationURL, withIntermediateDirectories: true)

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
            try? fileManager.removeItem(at: destinationURL)
            return false
        }
    }
}
