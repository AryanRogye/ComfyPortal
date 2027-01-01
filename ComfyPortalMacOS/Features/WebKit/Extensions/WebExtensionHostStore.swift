//
//  WebExtensionHostStore.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/24/26.
//

import WebKit

/// Every profile gets its own "host". A host runs the extensions for that one profile.
/// This class holds on to all the hosts, so you can ask for the one you need.
///
/// Example: the Work profile and the Default profile each have their own host,
/// so Bitwarden can be logged in on one and not the other.
@MainActor
final class WebExtensionHostStore {

    static let shared = WebExtensionHostStore()
    private init() {}

    /// All the hosts we've made so far. The UUID is the profile's id.
    private(set) var hosts: [UUID: WebExtensionHost] = [:]

    /// Runs when an extension wants to open a new tab, like Bitwarden opening its login page.
    ///
    /// We get the URL, and true if we should switch to the new tab.
    /// We give back the new tab's id, or nil if it didn't open.
    /// AppCoordinator sets this when the app starts.
    var onOpenNewTab: ((URL, Bool) -> (WebViewModel.ID)?)?

    /// Makes a host for every profile when the app starts,
    /// so extensions are ready sooner.
    public func warm(for profiles: [BrowserProfile]) {
        for profile in profiles {
            _ = host(for: profile)
        }
    }

    /// Gives you the host for a profile. If there isn't one yet, it makes one.
    ///
    /// Don't add @discardableResult. Making a host also starts loading its extensions,
    /// so we want it to be obvious when someone calls this and ignores the result.
    func host(for profile: BrowserProfile) -> WebExtensionHost {
        if let host = hosts[profile.id] {
            return host
        }

        // Tabs can load before AppCoordinator sets onOpenNewTab, so it might still be nil here.
        // That's why we check it later, when an extension actually opens a tab.
        let host = WebExtensionHost(profile: profile) { [weak self] url, isActive in
            guard let self else { return nil }
            return self.onOpenNewTab?(url, isActive)
        }
        hosts[profile.id] = host
        return host
    }
}
