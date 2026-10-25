//
//  FavoritesContainerView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/25/26.
//

import AppKit
import SwiftUI

// AppKit owns this snapshot; observing it during updateNSView would make
// writing the next snapshot invalidate the representable itself.
final class FavoritesContainerState {
    var favorites: [FavoriteItem]

    /// Favorites Width is 200px max
    /// when empty its 200px showing a drop
    /// else its the maxCount
    public var width: CGFloat {
        200
    }

    init(
        favorites: [FavoriteItem]
    ) {
        self.favorites = favorites
    }
}

final class FavoritesContainerView: NSView {

    let state: FavoritesContainerState
    let backgroundView = FavoritesBackgroundView()
    private var tabViews: [UUID: NSView] = [:]

    init(
        favoriteState: FavoritesContainerState
    ) {
        self.state = favoriteState
        super.init(frame: .zero)


        addSubview(backgroundView)
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }

    func updateTabs(off bounds: NSRect) {
        let tabVerticalInset = PinnedTabLayoutMath.verticalInset
        let extraTopInset = PinnedTabLayoutMath.extraTopInset
        frame = NSRect(
            x: bounds.minX,
            y: bounds.minY + (tabVerticalInset - extraTopInset),
            width: state.width,
            height: max(0, bounds.height - tabVerticalInset * 2)
        )

        guard !state.favorites.isEmpty else { return }

        let widths = FavoriteTabLayoutMath.tabWidths(
            count: state.favorites.count,
            availableWidth: state.width
        )

        /// seen helps us remove tabs that got removed
        var seen = Set<UUID>()

        /// x starts at the left side
        var x = frame.minX

        let tabY = self.bounds.minY
        let tabHeight = self.bounds.height

        for (i, tab) in state.favorites.enumerated() {

            /// insert into the seen
            seen.insert(tab.id)

            /// create frame, pre determined by the widths array
            let frame = NSRect(
                x: x,
                y: tabY,
                width: widths[i],
                height: tabHeight
            )

            /// x advances by the width
            x += widths[i]

            let view = NSView(frame: frame)
            view.wantsLayer = true
            view.layer?.cornerRadius = 12
            view.layer?.borderWidth = 1
            view.layer?.borderColor = NSColor.gray.cgColor

            addSubview(view)
            tabViews[tab.id] = view
        }

        /// remove unseen views
        for id in tabViews.keys.filter({ !seen.contains($0) }) {
            tabViews[id]?.removeFromSuperview()
            tabViews[id] = nil
        }
    }
}

enum FavoriteTabLayoutMath {

    static let maxWidth: CGFloat = 200

    static func tabWidths(
        count: Int,
        availableWidth: CGFloat
    ) -> [CGFloat] {
        guard count > 1 else {
            return [maxWidth]
        }

        let width = min(
            maxWidth,
            availableWidth / CGFloat(count)
        )

        return Array(repeating: width, count: count)
    }
}
