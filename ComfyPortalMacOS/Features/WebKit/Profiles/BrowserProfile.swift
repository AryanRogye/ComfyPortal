//
//  BrowserProfile.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/19/26.
//

import Foundation
import WebKit

struct BrowserProfile: Codable, Identifiable {
    let id: UUID
    let name: String
    let isDefault: Bool

    func websiteDataStore() -> WKWebsiteDataStore {
        if isDefault {
            return .default()
        }
        return WKWebsiteDataStore(forIdentifier: id)
    }
}

@Observable
@MainActor
final class BrowserStore {

    /// ~/Library/Application Support/ComfyPortal/Profiles.json
    public let profileUrl: URL

    private let encoder = JSONEncoder()

    init() {
        self.profileUrl = URL.applicationSupportDirectory
            .appending(path: "ComfyPortal", directoryHint: .isDirectory)
            .appending(path: "Profiles.json", directoryHint: .notDirectory)

        try? FileManager.default.createDirectory(
            at: profileUrl.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        createDefaultProfileIfDoesntExist()
    }

    private func createDefaultProfileIfDoesntExist() {

        createProfileJsonFileIfDoesntExist()

        /// get data, if isempty then that means that default is not in there
        guard let data = try? Data(contentsOf: profileUrl), data.isEmpty else {
            return
        }

        /// profile for default
        let profile = BrowserProfile(id: UUID(), name: "Default", isDefault: true)


        /// encode profile
        guard var encoded = try? encoder.encode([profile]) else {
            return
        }

        encoded.append(contentsOf: "\n".utf8)

        try? encoded.write(to: profileUrl, options: .atomic)
    }

    private func createProfileJsonFileIfDoesntExist() {
        if !FileManager.default.fileExists(atPath: profileUrl.path) {
            try? Data().write(to: profileUrl)
        }
    }
}
