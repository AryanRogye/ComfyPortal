//
//  WebExtensionStore.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/25/26.
//

import Foundation

@Observable
@MainActor
final class WebExtensionStore {
    static let shared = WebExtensionStore()
    private(set) var extensions: [SafariExtension] = []
    let reloadQueue = TaskQueue()

    private init() {
        requestReload()
    }

    public func requestReload() {
        reloadQueue.enqueue { [weak self] in
            guard let self else { return }
            await self.reload()
        }
    }

    private func reload() async {
        self.extensions = await WebExtensionDiscovery.installedExtensions()
    }
}
