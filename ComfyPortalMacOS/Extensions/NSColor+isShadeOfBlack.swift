//
//  NSColor+isShadeOfBlack.swift
//  ComfyNotch
//
//  Created by Aryan Rogye on 7/10/25.
//

import AppKit
import SwiftUI

extension Color {
    func isDark(threshold: CGFloat = 0.6) -> Bool {
        NSColor(self).isDark(threshold: threshold)
    }
}

extension NSColor {
    func isDark(threshold: CGFloat = 0.6) -> Bool {
        guard let color = usingColorSpace(.sRGB) else {
            return false
        }

        let luminance =
        0.2126 * color.redComponent +
        0.7152 * color.greenComponent +
        0.0722 * color.blueComponent

        return luminance <= threshold
    }
}
