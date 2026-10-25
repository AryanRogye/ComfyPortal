//
//  FavoriteTabContainer.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/25/26.
//

import AppKit
import SwiftUI

final class FavoriteTabContainer: NSView {

    private let vm: FavoriteContainerViewModel
    private let hostingView: NSHostingView<FavoriteContainerView>

    private var lastDragX: CGFloat?
    private let onDrag: (DragDirection) -> Void
    private let onDragStop: () -> Void

    private let favorite: FavoriteItem
    private let onClick: (any Tab) -> Void
    private let onPinTab: (FavoriteItem) -> Void
    private let onUnFavoriteTab: (FavoriteItem) -> Void

    /// Hover Information
    /// when we hover over a a tab for > 0.5 seconds we'll show info about the tab
    private let onHoverAreaForTab: (HoverTabInfo?) -> Void
    private var hoverTask: Task<Void, Never>?
    private var isPreviewVisible = false
    private let onHover: (Bool, NSRect) -> Void

    init(
        frame: NSRect,
        favorite: FavoriteItem,
        isActive: Bool,
        iconColor: Color?,
        faviconService: FaviconService,
        backgroundColor: Color,
        onHover: @escaping (Bool, NSRect) -> Void,
        onHoverAreaForTab: @escaping (HoverTabInfo?) -> Void,
        onCloseTab: @escaping (any Tab) -> Void,
        onClick: @escaping (any Tab) -> Void,
        onPinTab: @escaping (FavoriteItem) -> Void,
        onUnFavoriteTab: @escaping (FavoriteItem) -> Void,
        onDrag: @escaping (DragDirection) -> Void,
        onDragStop: @escaping () -> Void,
    ) {
        self.vm = .init(
            favorite: favorite,
            isActive: isActive,
            iconColor: iconColor,
            faviconService: faviconService,
            isDragging: false,
            backgroundColor: backgroundColor,
            onCloseTab: onCloseTab,
        )
        let hostingView = NSHostingView(
            rootView: FavoriteContainerView(vm: vm)
        )
        self.onClick = onClick
        self.onPinTab = onPinTab
        self.onUnFavoriteTab = onUnFavoriteTab
        self.onDrag = onDrag
        self.onHover = onHover
        self.onDragStop = onDragStop
        self.hostingView = hostingView
        self.favorite = favorite
        self.onHoverAreaForTab = onHoverAreaForTab

        super.init(frame: frame)

        hostingView.sizingOptions = []
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hostingView)
        NSLayoutConstraint.activate([
            hostingView.topAnchor.constraint(equalTo: topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: bottomAnchor),
            hostingView.leadingAnchor.constraint(equalTo: leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])
    }

    /// Update only what changed so Observation doesn't invalidate for nothing
    func update(isActive: Bool, iconColor: Color?) {
        if vm.isActive != isActive { vm.isActive = isActive }
        if vm.iconColor != iconColor { vm.iconColor = iconColor }
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implelmented")
    }
}

// MARK: - Tapping Related
extension FavoriteTabContainer {
    /// Clicking on the tab
    override func mouseDown(with event: NSEvent) {
        window?.isMovable = false
        lastDragX = event.locationInWindow.x
        if case .tab(let tab) = favorite {
            onClick(tab)
        }
    }

    override func mouseUp(with event: NSEvent) {
        onDragStop()
        lastDragX = nil

        if let bar = superview {
            let point = bar.convert(event.locationInWindow, from: nil)
            window?.isMovable = !bar.bounds.contains(point)
        }

        super.mouseUp(with: event)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}

// MARK: - Hover Related
extension FavoriteTabContainer {

    /// Allow Hover
    override func updateTrackingAreas() {
        super.updateTrackingAreas()

        trackingAreas.forEach { removeTrackingArea($0) }

        let area = NSTrackingArea(
            rect: .zero,
            options: [
                .mouseEnteredAndExited,
                .activeAlways,
                .inVisibleRect
            ],
            owner: self,
            userInfo: nil
        )

        addTrackingArea(area)
    }

    /// What happens when we do hover
    override func mouseEntered(with event: NSEvent) {
        guard !isPreviewVisible else { return }
        guard hoverTask == nil else { return }
        guard let superview else { return }

        onHover(true, frame)

//        hoverTask = Task { @MainActor in
//            try? await Task.sleep(for: .seconds(1))
//            guard !Task.isCancelled else { return }
//            isPreviewVisible = true
//            let point = superview.convert(
//                event.locationInWindow,
//                from: nil
//            )
//            onHoverAreaForTab(.init(tab: tab, point: point))
//        }
    }

    /// What happens when we exit hover
    override func mouseExited(with event: NSEvent) {
        onHover(false, frame)
        hoverTask?.cancel()
        hoverTask = nil
        isPreviewVisible = false
        onHoverAreaForTab(nil)
    }

}



// MARK: - SwiftUI
extension FavoriteTabContainer {

    @Observable
    @MainActor
    fileprivate final class FavoriteContainerViewModel {
        let favorite: FavoriteItem
        var isActive: Bool
        var iconColor: Color?
        var faviconService: FaviconService
        var isDragging: Bool
        var backgroundColor: Color
        var onCloseTab: (any Tab) -> Void

        init(
            favorite: FavoriteItem,
            isActive: Bool,
            iconColor: Color? = nil,
            faviconService: FaviconService,
            isDragging: Bool,
            backgroundColor: Color,
            onCloseTab: @escaping (any Tab) -> Void
        ) {
            self.favorite = favorite
            self.isActive = isActive
            self.iconColor = iconColor
            self.faviconService = faviconService
            self.isDragging = isDragging
            self.backgroundColor = backgroundColor
            self.onCloseTab = onCloseTab
        }
    }

    struct FavoriteContainerView: View {

        @Bindable fileprivate var vm:
            FavoriteContainerViewModel

        var body: some View {
            Group {
                switch vm.favorite {
                case .tab(let pinnedTab):
                    NSTabRow(
                        tab: pinnedTab,
                        isActive: vm.isActive,
                        isDisabled: false,
                        color: vm.iconColor,
                        faviconService: vm.faviconService,
                        onCloseTab: vm.onCloseTab
                    )
                case .folder(let favoriteFolder):
                    Text("Folder")
                }
            }
            .ignoresSafeArea()
        }
    }
}
