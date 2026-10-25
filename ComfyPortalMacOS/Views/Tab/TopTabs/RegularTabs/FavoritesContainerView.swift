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

    init(
        favorites: [FavoriteItem]
    ) {
        self.favorites = favorites
    }
}

final class FavoritesContainerView: NSView {

    let state: FavoritesContainerState
    private let emptyHostingView = NSHostingView(
        rootView: EmptyFavoritesContainerView()
    )

    init(
        favoriteState: FavoritesContainerState
    ) {
        self.state = favoriteState
        super.init(frame: .zero)

        emptyHostingView.sizingOptions = []
        emptyHostingView.frame = bounds
        emptyHostingView.autoresizingMask = [.width, .height]

        addSubview(emptyHostingView)
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }

    func updateTabs() {
        emptyHostingView.isHidden = !state.favorites.isEmpty
    }
}

extension FavoritesContainerView {
    struct EmptyFavoritesContainerView: View {
        var body: some View {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.gray.opacity(0.06))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(
                            Color.gray.opacity(0.5),
                            style: StrokeStyle(
                                lineWidth: 1.5,
                                dash: [6, 5]
                            )
                        )
                }
                .overlay {
                    HStack(spacing: 8) {
                        Image(systemName: "plus.square.dashed")
                            .font(.system(size: 14, weight: .light))

                        Text("Drop Favorites Here")
                            .font(.system(size: 12))
                    }
                    .foregroundStyle(.secondary)
                }
                .ignoresSafeArea()
        }
    }
}
