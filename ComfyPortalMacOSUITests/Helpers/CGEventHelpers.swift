//
//  CGEventHelpers.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/23/26.
//

import AppKit

extension CGEvent {
    static func event(
        keyboardEventSource: CGEventSource?,
        key: EventKey,
        keyDown: Bool
    ) -> CGEvent? {
        return self.init(
            keyboardEventSource: keyboardEventSource,
            virtualKey: key.rawValue,
            keyDown: keyDown
        )
    }
}
extension CGEvent? {
    func tap() {
        self?.post(tap: .cghidEventTap)
    }
}

enum EventKey: UInt16 {
    case controlKey = 0x3B
    case tab = 0x30
    case backtick = 0x32
}

