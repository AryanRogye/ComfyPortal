//
//  SafariExtension.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/24/26.
//

import AppKit

/// `nonisolated` so `WebExtensionDiscovery` can build these off the main thread.
nonisolated struct SafariExtension: Hashable, Identifiable {
    let id = UUID()
    let appName: String
    let url: URL
    let image: NSImage
}
