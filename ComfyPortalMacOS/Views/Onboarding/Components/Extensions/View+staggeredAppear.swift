//
//  View+staggeredAppear.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/8/26.
//

import SwiftUI

extension View {
    /// Fades this view in after `delay` seconds. See `StaggeredAppear`.
    func staggeredAppear(delay: Double) -> some View {
        modifier(StaggeredAppear(delay: delay))
    }
}

/// Fades a block up out of a blur after `delay`. Used to stagger page content.
private struct StaggeredAppear: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let delay: Double
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            .opacity(isVisible ? 1 : 0)
            .blur(radius: isVisible ? 0 : 10)
            .offset(y: isVisible ? 0 : 14)
            .onAppear {
                if reduceMotion {
                    isVisible = true
                    return
                }
                withAnimation(.spring(duration: 0.8, bounce: 0.2).delay(delay)) {
                    isVisible = true
                }
            }
    }
}
