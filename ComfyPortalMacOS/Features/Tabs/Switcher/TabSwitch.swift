//
//  TabSwitch.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/11/26.
//

import Foundation
import AppKit

extension TabSwitcher {
    /// Class allows us to modify the image container and the view will reflect it
    @Observable
    @MainActor
    class TabSwitch: Identifiable, Equatable {
        static func == (lhs: borrowing TabSwitcher.TabSwitch, rhs: borrowing TabSwitcher.TabSwitch) -> Bool {
            lhs.id == rhs.id
        }

        enum `Type` {
            case regular
            case pinned
        }

        struct ImageContainer: Hashable {
            var image: NSImage?
            var lastTaken: Date?

            init() {
                self.image = nil
                self.lastTaken = nil
            }

            init(image: NSImage? = nil, lastTaken: Date = .now) {
                self.image = image
                self.lastTaken = lastTaken
            }
        }

        var id: WebViewModel.ID
        var image: ImageContainer
        var type: `Type`

        init(id: WebViewModel.ID, image: ImageContainer, type: Type) {
            self.id = id
            self.image = image
            self.type = type
        }
    }
}
