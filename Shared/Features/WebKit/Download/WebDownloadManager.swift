//
//  WebDownloadManager .swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/18/26.
//

import Foundation
import WebKit

@Observable
@MainActor
final class WebDownloadManager {
    /// A server can require downloading even when WebKit supports the MIME type
    /// (for example, a Canvas attachment served as video/quicktime).
    nonisolated static func shouldDownload(_ response: URLResponse, canShowMIMEType: Bool) -> Bool {
        guard canShowMIMEType else { return true }
        guard let response = response as? HTTPURLResponse,
              let disposition = response.value(forHTTPHeaderField: "Content-Disposition") else { return false }
        let type = disposition.split(separator: ";", maxSplits: 1).first?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return type?.caseInsensitiveCompare("attachment") == .orderedSame
    }

    private(set) var downloadURL: URL?
    private(set) var sessionDownloads: [URL] = []
    private var reservedURLs = Set<URL>()
    var activeDownloads: [ObjectIdentifier: WKDownload] = [:]
    var delegates: [ObjectIdentifier: WKDownloadDelegate] = [:]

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

    func retain(_ download: WKDownload, delegate: WKDownloadDelegate) {
        let id = ObjectIdentifier(download)
        activeDownloads[id] = download
        delegates[id] = delegate
    }

    func release(_ download: WKDownload) {
        let id = ObjectIdentifier(download)
        activeDownloads.removeValue(forKey: id)
        delegates.removeValue(forKey: id)
    }

    func reserveDestination(
        in directory: URL,
        filename: String
    ) -> URL {
        let original = directory.appendingPathComponent(filename)
        let name = original.deletingPathExtension().lastPathComponent
        let ext = original.pathExtension

        var candidate = original
        var index = 1

        while FileManager.default.fileExists(atPath: candidate.path)
                || reservedURLs.contains(candidate) {

            let newName = ext.isEmpty
            ? "\(name) (\(index))"
            : "\(name) (\(index)).\(ext)"

            candidate = directory.appendingPathComponent(newName)
            index += 1
        }

        reservedURLs.insert(candidate)
        return candidate
    }

    func releaseDestination(_ url: URL) {
        reservedURLs.remove(url)
    }
}
