//
//  TabExpirationManager.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/11/26.
//

import Foundation
import Defaults

@Observable
@MainActor
final class TabExpirationManager: TabExpirationProviding {

    var expirationTask: Task<Void, Never>?
    var onGetTabs: (() -> [RegularTab])?
    var onCloseTab: ((RegularTab) -> Void)?
    var waitTime: Double

    var tabExpirationTime: TabExpirationTime = Defaults[.tabExpirationTime] {
        didSet {
            stop()
            Defaults[.tabExpirationTime] = tabExpirationTime
            if tabExpirationTime != .never {
                start()
            }
        }
    }

    init(waitTime: Double = 300) {
        self.waitTime = waitTime
        if tabExpirationTime != .never {
            start()
        }
    }
}
