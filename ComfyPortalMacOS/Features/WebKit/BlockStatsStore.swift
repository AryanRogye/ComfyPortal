//
//  BlockStatsStore.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/12/26.
//

import Foundation

@Observable
@MainActor
final class BlockStatsStore {
    private(set) var blockedUrls: [URL] = []

    var blockedCount: Int {
        blockedUrls.count
    }

    var urlInfo: [String: Int] {
        var counts: [String: Int] = [:]
        for url in blockedUrls {
            let host = url.host ?? "unknown"
            counts[host, default: 0] += 1
        }
        return counts
    }

    public func clearList() {
        blockedUrls.removeAll()
    }

    public func add(_ url: URL) {
        blockedUrls.append(url)
    }
}
