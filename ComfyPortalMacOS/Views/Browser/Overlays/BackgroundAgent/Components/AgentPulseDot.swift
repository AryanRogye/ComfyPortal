//
//  AgentPulseDot.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/30/26.
//

import SwiftUI

/// Small glowing dot that breathes while the agent works.
struct AgentPulseDot: View {

    var body: some View {
        TimelineView(.animation) { context in
            let pulse = (sin(context.date.timeIntervalSinceReferenceDate * 3) + 1) / 2

            Circle()
                .fill(.blue)
                .frame(width: 8, height: 8)
                .shadow(color: .blue.opacity(0.4 + pulse * 0.4), radius: 3 + pulse * 4)
                .scaleEffect(0.85 + pulse * 0.2)
        }
        .frame(width: 12, height: 12)
    }
}
