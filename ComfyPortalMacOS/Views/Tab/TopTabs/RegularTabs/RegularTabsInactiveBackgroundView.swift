//
//  RegularTabsInactiveBackgroundView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/11/26.
//

import AppKit
import SwiftUI
import Defaults

final class RegularTabsInactiveBackgroundView: NSView {

    private var frames: [UUID: NSHostingView<InactiveTabView>] = [:]

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()

        guard let superview else { return }

        let inset = PinnedTabLayoutMath.verticalInset
        let shift = PinnedTabLayoutMath.extraTopInset
        let extraBottomInset = PinnedTabLayoutMath.extraBottomInset

        NSLayoutConstraint.activate([
            topAnchor.constraint(
                equalTo: superview.topAnchor,
                constant: inset + shift
            ),
            bottomAnchor.constraint(
                equalTo: superview.bottomAnchor,
                constant: -(inset - shift + extraBottomInset)
            ),
            leadingAnchor.constraint(equalTo: superview.leadingAnchor),
            trailingAnchor.constraint(equalTo: superview.trailingAnchor)
        ])
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func removeFrame(for id: UUID) {
        guard let view = frames.removeValue(forKey: id) else {
            return
        }

        view.removeFromSuperview()
    }

    public func addFrame(_ frame: NSRect, withID id: UUID) {
        let adjustedFrame = NSRect(
            x: frame.minX,
            y: bounds.minY,
            width: frame.width,
            height: bounds.height
        )
        if let frame = frames[id] {
            guard adjustedFrame != frame.frame else { return }
            frame.frame = adjustedFrame
            return
        }

        let hostingView = NSHostingView(
            rootView: InactiveTabView()
        )
        hostingView.sizingOptions = []
        hostingView.frame = adjustedFrame
        addSubview(hostingView)
        frames[id] = hostingView
    }

    fileprivate struct InactiveTabView: View {

        @Environment(\.colorScheme) var colorScheme

        @Default(.darkModeTabBorderOpacity)
        private var darkModeTabBorderOpacity

        @Default(.lightModeTabBorderOpacity)
        private var lightModeTabBorderOpacity

        var body: some View {
            RoundedRectangle(cornerRadius: 14)
                .stroke(
                    .gray.opacity(colorScheme == .dark ? darkModeTabBorderOpacity : lightModeTabBorderOpacity),
                    style: .init(lineWidth: 1)
                )
                .ignoresSafeArea()
                .padding(.horizontal, 4)
        }
    }
}
