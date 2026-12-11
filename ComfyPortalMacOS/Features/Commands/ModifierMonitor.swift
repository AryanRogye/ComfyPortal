//
//  ModifierMonitor.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/11/26.
//

import AppKit

final class ModifierMonitor {

    static let shared = ModifierMonitor()

    private var localMonitor: Any?

    private(set) var isHoldingShift: Bool = false

    private init() {
        startMonitor()
    }

    deinit {
        stopMonitor()
    }

    private func startMonitor() {
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyUp]) { [weak self] event in
            guard let self else { return event }
            self.isHoldingShift = event.modifierFlags.contains(.shift)
            return event
        }
    }

    private func stopMonitor() {
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
    }
}
