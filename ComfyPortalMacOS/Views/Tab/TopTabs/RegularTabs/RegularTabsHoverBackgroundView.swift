//
//  RegularTabsHoverBackgroundView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/11/26.
//

import AppKit
import SwiftUI

final class RegularTabsHoverBackgroundView: NSView {

    var hoverTabFrame: NSRect?
    private var hoverView: NSHostingView<TabHoverShape>?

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

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func setHoverFrame(_ frame: NSRect) {
        let adjustedFrame = NSRect(
            x: frame.minX,
            y: bounds.minY,
            width: frame.width,
            height: bounds.height
        )

        guard adjustedFrame != hoverTabFrame else { return }

        hoverTabFrame = adjustedFrame
        placeHover(adjustedFrame)
    }

    public func clearHoverFrame() {
        hoverTabFrame = nil
        self.hoverView?.isHidden = true
    }

    private func placeHover(_ frame: NSRect) {
        if let hoverView {
            hoverView.isHidden = false
            hoverView.frame = frame
        } else {
            let hostingView = NSHostingView(
                rootView: TabHoverShape()
            )
            hostingView.sizingOptions = []
            hostingView.frame = frame
            addSubview(hostingView)
            self.hoverView = hostingView
        }
    }

    fileprivate struct TabHoverShape: View {
        var body: some View {
            RoundedRectangle(cornerRadius: 14)
                .fill(.gray.opacity(0.15))
                .ignoresSafeArea()
                .padding(.horizontal, 4)
        }
    }
}
