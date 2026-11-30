//
//  BackgroundAgentTabIndicator.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/30/26.
//

import SwiftUI
import WebKit

struct BackgroundAgentTabIndicator: View {

    @Bindable var tabManager: TabManager
    let tabsBeingWorkedOnInBackground: [WebViewModel]
    @State private var isShowing: Bool = false

    /// One renderer shared by the collapsed orb and the stack's footer bar,
    /// so spin and morph carry over when the stack opens or closes.
    @State private var orb = OrbRenderer()

    /// Shared so the collapsed pill morphs into the expanded footer bar.
    @Namespace private var agentNamespace

    var count: Int {
        tabsBeingWorkedOnInBackground.count
    }

    var isBeingWorkedOn: Bool {
        count > 0
    }

    var body: some View {
        if isBeingWorkedOn {
            Group {
                if isShowing {
                    StackedAgentWebViews(
                        isShowing: $isShowing,
                        tabs: tabsBeingWorkedOnInBackground,
                        orb: orb,
                        namespace: agentNamespace
                    )
                    .transition(
                        .scale(scale: 0.2, anchor: .bottomLeading)
                        .combined(with: .opacity)
                    )
                } else {
                    AgentIndicator(
                        isShowing: $isShowing,
                        count: count,
                        orb: orb,
                        namespace: agentNamespace
                    )
                    .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .padding(12)
            /// MCP calls are only a few milliseconds long, much shorter than the orb's morph,
            /// so going straight back would never show any motion.
            /// Morph into `.orb` while calls run, and settle to `.thinking` after a quiet period.
            /// `.task(id:)` cancels the pending settle as soon as another call starts.
            .task(id: tabManager.isMCPCallActive) {
                guard let orb else { return }
                if tabManager.isMCPCallActive {
                    /// `!= .orb` instead of `== .thinking` so a call that lands before
                    /// the first settle (while still `.logo`) also morphs.
                    if orb.state != .orb {
                        orb.state = .orb
                    }
                } else {
                    try? await Task.sleep(for: .seconds(3))
                    guard !Task.isCancelled else { return }
                    orb.state = .thinking
                }
            }
        }
    }
}
