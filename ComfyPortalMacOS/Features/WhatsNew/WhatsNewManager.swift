//
//  WhatsNewManager.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/29/26.
//

import Foundation
import Defaults

@Observable
@MainActor
final class WhatsNewManager {

    private var lastVersionSeen: String = Defaults[.lastVersionSeen] {
        didSet {
            Defaults[.lastVersionSeen] = lastVersionSeen
        }
    }

    var shouldShowWhatsNew: Bool = false
    let release: String?

    init() {
        let version = Bundle.main.versionNumber
        release = Bundle.main.url(
            forResource: version,
            withExtension: "json",
        ).flatMap {
            return try? String(contentsOf: $0, encoding: .utf8)
        }
        shouldShowWhatsNew = release != nil && lastVersionSeen != version
    }

    public func updateLastVersionSeen() {
        lastVersionSeen = getCurrentVersion()
        shouldShowWhatsNew = false
    }

    public func getCurrentVersion() -> String {
        "\(Bundle.main.versionNumber)"
    }
}
