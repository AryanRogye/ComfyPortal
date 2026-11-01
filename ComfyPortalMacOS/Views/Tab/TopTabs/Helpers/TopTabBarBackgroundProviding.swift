//
//  TopTabBarBackgroundProviding.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/19/26.
//

import AppKit
import SwiftUI

class TopTabBarBackgroundProviding: NSView {

    var vm: TopTabBarBackgroundViewModelProviding?
    var activeTabFrame: NSRect?
    var selectedTabBackgroundColor: Color
    var hoverTabFrame: NSRect?

    init(frame: NSRect, selectedTabBackgroundColor: Color) {
        self.selectedTabBackgroundColor = selectedTabBackgroundColor
        super.init(frame: frame)
        self.selectedTabBackgroundColor = selectedTabBackgroundColor
    }

    public func updateBackgroundColor(backgroundColor: Color) {
        self.selectedTabBackgroundColor = backgroundColor
        self.vm?.backgroundColor = selectedTabBackgroundColor
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }
}

protocol TopTabBarBackgroundViewModelProviding {
    var backgroundColor: Color { get set }
}
