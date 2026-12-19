//
//  ProfileStore.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/19/26.
//

import Foundation

@Observable
@MainActor
final class ProfileStore {

    /// ~/Library/Application Support/ComfyPortal/Profiles.json
    public let profileUrl: URL

    private let encoder = JSONEncoder()

    var profiles: [BrowserProfile] = []

    init() {
        self.profileUrl = URL.applicationSupportDirectory
            .appending(path: "ComfyPortal", directoryHint: .isDirectory)
            .appending(path: "Profiles.json", directoryHint: .notDirectory)

        try? FileManager.default.createDirectory(
            at: profileUrl.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        loadProfiles()
        createDefaultProfileIfDoesntExist()
    }

    private func loadProfiles() {
        guard FileManager.default.fileExists(atPath: profileUrl.path) else {
            return
        }

        do {
            let data = try Data(contentsOf: profileUrl)
            profiles = try JSONDecoder().decode(
                [BrowserProfile].self,
                from: data
            )
        } catch {
            print("Failed to load profiles: \(error)")
        }
    }

    private func createDefaultProfileIfDoesntExist() {
        guard !profiles.contains(where: \.isDefault) else {
            return
        }

        let profile = BrowserProfile(
            id: UUID(),
            name: "Default",
            isDefault: true
        )

        profiles.append(profile)
        saveProfiles()
    }

    private func saveProfiles() {
        do {
            let data = try encoder.encode(profiles)
            try data.write(to: profileUrl, options: .atomic)
        } catch {
            print("Failed to save profiles: \(error)")
        }
    }
}
