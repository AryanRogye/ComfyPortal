//
//  Color+lighten_darken.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

import SwiftUI

extension Color {
    func lightened(by amount: CGFloat) -> Color {
        Color(
            nsColor: NSColor(self).blended(
                withFraction: amount,
                of: .white
            ) ?? NSColor(self)
        )
    }

    func darkened(by amount: CGFloat) -> Color {
        Color(
            nsColor: NSColor(self).blended(
                withFraction: amount,
                of: .black
            ) ?? NSColor(self)
        )
    }
}
