//
//  OrbSlot.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/8/26.
//

import SwiftUI

/// A placeholder that tells the shared orb where to sit on this page.
/// The orb itself lives in `orbHost` and animates between slots.
///
/// Example:
/// ```swift
/// OrbSlot(step: .welcome, size: 220)
/// ```
struct OrbSlot: View {
    @Environment(OnboardingModel.self) private var model
    let step: OnboardingStep
    let size: CGFloat

    var body: some View {
        Group {
            if model.orb == nil {
                Image(systemName: "bed.double.fill")
                    .font(.system(size: size * 0.4))
                    .foregroundStyle(.tint)
            } else {
                Color.clear
            }
        }
        .frame(width: size, height: size)
        .orbSurfaceAnchor(isActive: model.step == step && !model.isFinished)
    }
}
