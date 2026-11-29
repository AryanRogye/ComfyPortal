//
//  SafariExtension.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/24/26.
//

import AppKit

/// `nonisolated` so `WebExtensionDiscovery` can build these off the main thread.
nonisolated struct SafariExtension: Hashable, Identifiable {
    /// Stable across reloads so SwiftUI keeps the same row instead of treating it as new.
    /// Installed extensions point at `.../Name-Extension/Resources` and discovered ones at the `.appex`,
    /// so the two never collide.
    var id: URL { url }
    let appName: String
    /// The `.appex`'s own bundle identifier, not the containing app's.
    /// Example: `com.bitwarden.desktop.safari`
    let bundleIdentifier: String
    let url: URL
    let image: NSImage
}
