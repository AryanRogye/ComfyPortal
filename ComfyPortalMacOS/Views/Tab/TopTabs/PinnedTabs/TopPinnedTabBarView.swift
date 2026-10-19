//
//  TopPinnedTabBarView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/19/26.
//

import AppKit

struct TopPinnedState {
    var pinnedTabs: [any Tab]
}

final class TopPinnedTabBarView: NSView {

    var state: TopPinnedState

    init(state: TopPinnedState) {
        self.state = state
        super.init(frame: .zero)

        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    override var intrinsicContentSize: NSSize {
        NSSize(
            width: PinnedTabLayoutMath.determineWidthForPinnedTabs(
                withCount: state.pinnedTabs.count
            ),
            height: NSView.noIntrinsicMetric
        )
    }

    override func layout() {
        super.layout()
        updateTabs()
    }

    private func updateTabs() {
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }
}
