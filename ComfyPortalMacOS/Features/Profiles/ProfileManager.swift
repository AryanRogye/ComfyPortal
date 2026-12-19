//
//  ProfileManager.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/19/26.
//

import Foundation

@Observable
@MainActor
final class ProfileManager {

    private var profiles: [UUID: TabManager] = [:]

    private var selectedProfile: BrowserProfile

    var activeTabManager: TabManager {
        if let manager = profiles[selectedProfile.id] {
            return manager
        }

        let manager = TabManager(profileName: selectedProfile.name)
        profiles[selectedProfile.id] = manager
        return manager
    }

    private let profileStore = ProfileStore()

    init() {
        let profile = profileStore.profiles.first
        ?? BrowserProfile(id: UUID(), name: "Default", isDefault: true)

        self.selectedProfile = profile
        self.profiles[profile.id] = TabManager(profileName: profile.name)
    }
}
