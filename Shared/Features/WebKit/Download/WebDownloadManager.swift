//
//  WebDownloadManager .swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/18/26.
//

import Foundation

@Observable
@MainActor
final class WebDownloadManager {
    private(set) var downloadURL: URL?
    private(set) var sessionDownloads: [URL] = []

    static let downloadKey: String = "web-download-key"

    init() {
        if let url = Self.getStoredURL() {
            self.downloadURL = url
        } else {
            let url = FileManager.default.urls(
                for: .downloadsDirectory, in: .userDomainMask
            ).first
            self.downloadURL = url
        }
    }

    public func storeSessionUrl(_ url: URL) {
        self.sessionDownloads.append(url)
    }

    public func storeURL(_ url: URL) {
        Self.storeURLIntoDefaults(url)
        self.downloadURL = url
    }

    private static func storeURLIntoDefaults(_ url: URL) {
        UserDefaults.standard.set(url, forKey: downloadKey)
    }
    private static func getStoredURL() -> URL? {
        return UserDefaults.standard.url(forKey: downloadKey)
    }
}
