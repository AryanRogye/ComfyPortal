//
//  AgentIndicator.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/30/26.
//

import SwiftUI

struct AgentIndicator: View {

    @Binding var isShowing: Bool
    let count: Int
    /// Owned by `BackgroundAgentTabIndicator`, which also drives its state.
    let orb: OrbRenderer?
    let namespace: Namespace.ID

    var body: some View {
        if let orb {
            OrbView(renderer: orb)
                .frame(width: 40, height: 40)
                /// The Metal view swallows clicks, so catch them in SwiftUI on top of it.
                .overlay {
                    Color.clear
                        .contentShape(.circle)
                        .onTapGesture {
                            withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
                                isShowing.toggle()
                            }
                        }
                }
        } else {
            basicIndicator
        }
    }

    private var basicIndicator: some View {
        Button {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
                isShowing.toggle()
            }
        } label: {
            HStack(spacing: 8) {
                AgentPulseDot()

                Text(count.formatted())
                    .monospacedDigit()
                    .fontWeight(.medium)
                    .contentTransition(.numericText())

                Image(systemName: "chevron.up")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .font(.system(size: 12))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background {
                Capsule()
                    .fill(.regularMaterial)
                    .matchedGeometryEffect(id: "agentBar", in: namespace)
            }
            .overlay {
                Capsule()
                    .strokeBorder(.primary.opacity(0.08))
            }
        }
        .buttonStyle(.plain)
    }
}
