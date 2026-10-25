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
    var activeID: WebViewModel.ID?
    var iconColor: Color?
    var selectedTabBackgroundColor: Color
    let faviconService: FaviconService
    let onCloseTab: (any Tab) -> Void
    let onClick: (any Tab) -> Void
    let onPinTab: (any Tab) -> Void
    let onDragLeft: (Int) -> Void
    let onDragRight: (Int) -> Void
    let onHoverAreaForTab: (HoverTabInfo?) -> Void


    /// Favorites Width is 200px max
    /// when empty its 200px showing a drop
    /// else its the maxCount
    public var width: CGFloat {
        200
    }

    init(
        favorites: [FavoriteItem],
        activeID: WebViewModel.ID? = nil,
        iconColor: Color? = nil,
        selectedTabBackgroundColor: Color,
        faviconService: FaviconService,
        onCloseTab: @escaping (any Tab) -> Void,
        onClick: @escaping (any Tab) -> Void,
        onPinTab: @escaping (any Tab) -> Void,
        onDragLeft: @escaping (Int) -> Void,
        onDragRight: @escaping (Int) -> Void,
        onHoverAreaForTab: @escaping (HoverTabInfo?) -> Void
    ) {
        self.favorites = favorites
        self.activeID = activeID
        self.iconColor = iconColor
        self.selectedTabBackgroundColor = selectedTabBackgroundColor
        self.faviconService = faviconService
        self.onCloseTab = onCloseTab
        self.onClick = onClick
        self.onPinTab = onPinTab
        self.onDragLeft = onDragLeft
        self.onDragRight = onDragRight
        self.onHoverAreaForTab = onHoverAreaForTab
    }
}

final class FavoritesContainerView: NSView {

    let state: FavoritesContainerState
    var backgroundView : FavoritesBackgroundView?
    private var tabViews: [UUID: FavoriteTabContainer] = [:]

    private var lastActiveID: WebViewModel.ID?

    init(
        favoriteState: FavoritesContainerState
    ) {
        self.state = favoriteState
        super.init(frame: .zero)

        let background = FavoritesBackgroundView(selectedTabBackgroundColor: state.selectedTabBackgroundColor)
        addSubview(background)

        self.backgroundView = background
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }
}

// MARK: - Update Tabs
extension FavoritesContainerView {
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

        var containsActiveTab: Bool = false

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

            /// set isActive Flag
            let isActive = tab.id == state.activeID

            if let containerTabView = tabViews[tab.id] {
                containerTabView.frame = frame
                containerTabView.update(isActive: isActive, iconColor: state.iconColor)
            } else {
                let view = FavoriteTabContainer(
                    frame: frame,
                    favorite: tab,
                    isActive: state.activeID == tab.id,
                    iconColor: state.iconColor,
                    faviconService: state.faviconService,
                    backgroundColor: state.selectedTabBackgroundColor,
                    onHover: { [weak self] hovering, frame in
                        guard let self else { return }
                        if hovering {
                            self.backgroundView?.setHoverFrame(frame)
                        } else {
                            self.backgroundView?.clearHoverFrame()
                        }
                    },
                    onHoverAreaForTab: state.onHoverAreaForTab,
                    onCloseTab: state.onCloseTab,
                    onClick: state.onClick,
                    onPinTab: { favorite in
                    },
                    onUnFavoriteTab: { favorite in
                    },
                    onDrag: { direction in
                    },
                    onDragStop: {

                    }
                )

                addSubview(view)
                tabViews[tab.id] = view
            }

            /// if this current index is active, we tell the backgroundTabView to move
            /// but only animate if it has not been set before
            if isActive {
                containsActiveTab = true
                backgroundView?.setActiveFrame(frame, animated: tab.id != lastActiveID)
                lastActiveID = tab.id
            }
        }

        if !containsActiveTab {
            backgroundView?.clearActiveFrame()
        }

        /// remove unseen views
        for id in tabViews.keys.filter({ !seen.contains($0) }) {
            tabViews[id]?.removeFromSuperview()
            tabViews[id] = nil
        }
    }

}
