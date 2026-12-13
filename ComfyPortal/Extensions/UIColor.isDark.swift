//
//  UIColor.isDark.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/12/26.
//

import UIKit

extension UIColor {
    func isDark(threshold: CGFloat = 0.6) -> Bool {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0

        guard getRed(&r, green: &g, blue: &b, alpha: nil) else {
            return false
        }

        let luminance =
        0.2126 * r +
        0.7152 * g +
        0.0722 * b

        return luminance <= threshold
    }
}
