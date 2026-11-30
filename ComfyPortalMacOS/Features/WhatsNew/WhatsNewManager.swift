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

    init() {
        shouldShowWhatsNew = lastVersionSeen != getCurrentVersion()
    }

    public func updateLastVersionSeen() {
        lastVersionSeen = getCurrentVersion()
        shouldShowWhatsNew = false
    }

    public func getCurrentVersion() -> String {
        "\(Bundle.main.versionNumber)"
    }
}
