//
//  StackedAgentWebViews.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/30/26.
//

import SwiftUI
import WebKit

/// Stack of live-ish previews for the tabs an agent is working in.
/// Uses periodic snapshots instead of the real `WKWebView`, because putting the
/// web view in a second `NSViewRepresentable` reparents it out of the browser.
struct StackedAgentWebViews: View {

    @Binding var isShowing: Bool
    let tabs: [WebViewModel]
    let orb: OrbRenderer?
    let namespace: Namespace.ID

    @State private var selectedIndex: Int = 0
    @State private var snapshots: [WebViewModel.ID: NSImage] = [:]

    /// False while the cards are tucked behind the footer bar (on open and close).
    @State private var areCardsDealtOut = false

    /// Hovering the stack fans the back cards out so they are easier to see.
    @State private var isHoveringStack = false

    private let cardSize = CGSize(width: 300, height: 190)
    private let maxVisibleDepth = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .bottom) {
                ForEach(Array(tabs.enumerated()), id: \.element.id) { index, tab in
                    let depth = cardDepth(for: index)

                    card(for: tab, depth: depth)
                }
            }
            .frame(
                width: cardSize.width,
                height: cardSize.height + CGFloat(maxVisibleDepth) * 40,
                alignment: .bottom
            )
            .onHover { isHovering in
                withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                    isHoveringStack = isHovering
                }
            }

            footerBar
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.78), value: selectedIndex)
        .onAppear {
            withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
                areCardsDealtOut = true
            }
        }
        .task(id: tabs.map(\.id)) {
            /// Refresh snapshots while expanded so the user can watch the agent work.
            while !Task.isCancelled {
                /// Skip while closing: a snapshot landing mid-animation causes a visible hitch.
                if isShowing {
                    await refreshSnapshots()
                }
                try? await Task.sleep(for: .seconds(1.5))
            }
        }
    }

    /// One card in the stack. Depth 0 is the front card.
    ///
    /// Each step back is smaller, higher, tilted away, darker, and slightly blurred,
    /// which reads as real depth instead of a flat pile.
    @ViewBuilder
    private func card(for tab: WebViewModel, depth: Int) -> some View {
        let d = CGFloat(depth)
        let isFront = depth == 0
        let spacing: CGFloat = isHoveringStack ? 38 : 22

        AgentTabCard(tab: tab, snapshot: snapshots[tab.id], size: cardSize, isFront: isFront)
            .scaleEffect(1 - d * 0.075, anchor: .bottom)
            .rotation3DEffect(
                .degrees(isHoveringStack ? Double(d) * 4 : Double(d) * 9),
                axis: (x: 1, y: 0, z: 0),
                anchor: .bottom,
                perspective: 0.45
            )
            .offset(y: -d * spacing)
            .brightness(-Double(d) * 0.07)
            .blur(radius: isHoveringStack ? 0 : d * 0.9)
            .opacity(depth > maxVisibleDepth ? 0 : 1)
            /// Dealing animation: every card starts tucked behind the bar and springs up,
            /// back cards slightly later so the stack builds from front to back.
            .offset(y: areCardsDealtOut ? 0 : 90 + d * 10)
            .scaleEffect(areCardsDealtOut ? 1 : 0.8, anchor: .bottom)
            .opacity(areCardsDealtOut ? 1 : 0)
            .animation(
                .spring(response: 0.55, dampingFraction: 0.72).delay(Double(depth) * 0.06),
                value: areCardsDealtOut
            )
            .zIndex(-Double(depth))
            .allowsHitTesting(isFront)
            .onTapGesture { showNextCard() }
    }

    private var footerBar: some View {
        HStack(spacing: 8) {
            if let orb {
                OrbView(renderer: orb)
                    .frame(width: 22, height: 22)
                    /// Let clicks fall through instead of spinning the orb inside the bar.
                    .allowsHitTesting(false)
            } else {
                AgentPulseDot()
            }

            if !tabs.isEmpty {
                let tab = tabs[clampedSelectedIndex]
                Text(tab.pageTitle.isEmpty ? (tab.currentURL?.host() ?? "Untitled") : tab.pageTitle)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .contentTransition(.opacity)
                    .id(tab.id)
                    .transition(.push(from: .bottom).combined(with: .opacity))
            }

            Spacer(minLength: 8)

            if tabs.count > 1 {
                HStack(spacing: 4) {
                    ForEach(tabs.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == clampedSelectedIndex ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                            .frame(width: index == clampedSelectedIndex ? 12 : 5, height: 5)
                    }
                }
            }

            Button {
                collapse()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 18, height: 18)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .font(.system(size: 12, weight: .medium))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(width: cardSize.width)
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

    /// `selectedIndex` can point past the end when a tab finishes and leaves the stack.
    private var clampedSelectedIndex: Int {
        tabs.isEmpty ? 0 : selectedIndex % tabs.count
    }

    private func showNextCard() {
        guard tabs.count > 1 else { return }
        selectedIndex = (clampedSelectedIndex + 1) % tabs.count
    }

    /// Closes in one motion: the whole stack shrinks into the bottom-left corner
    /// (see the transition in `BackgroundAgentTabIndicator`).
    /// A separate "tuck the cards first" step made two overlapping animations and looked choppy.
    private func collapse() {
        withAnimation(.smooth(duration: 0.32)) {
            isShowing = false
        }
    }

    /// 0 is the front card, 1 is directly behind it, and so on.
    private func cardDepth(for index: Int) -> Int {
        (index - clampedSelectedIndex + tabs.count) % tabs.count
    }

    private func refreshSnapshots() async {
        let config = WKSnapshotConfiguration()
        config.snapshotWidth = NSNumber(value: Double(cardSize.width * 2))  // 2x for retina

        for tab in tabs {
            guard let webView = tab.webView else { continue }
            if let image = try? await webView.takeSnapshot(configuration: config) {
                snapshots[tab.id] = image
            }
        }
    }
}
