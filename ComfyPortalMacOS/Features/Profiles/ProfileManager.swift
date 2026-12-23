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

    private(set) var profiles: [UUID: TabManager] = [:]
    private(set) var selectedProfile: BrowserProfile
    private(set) var browserProfiles: [BrowserProfile] = []

    var activeTabManager: TabManager {
        if let manager = profiles[selectedProfile.id] {
            return manager
        }

        let manager = TabManager(profile: selectedProfile)
        profiles[selectedProfile.id] = manager
        return manager
    }

    private let profileStore = ProfileStore()

    init() {
        let profile = profileStore.profiles.first
        ?? BrowserProfile(id: UUID(), name: "Default", isDefault: true)

        self.browserProfiles = profileStore.profiles

        self.selectedProfile = profile
        self.profiles[profile.id] = TabManager(profile: profile)
    }
}
