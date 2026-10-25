//
//  FavoritesBackgroundView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/25/26.
//

import SwiftUI
import AppKit

final class FavoritesBackgroundView: TopTabBarBackgroundProviding {

    /// View for the `TabShapeContainer`
    private var hostingView: NSHostingView<FavoriteTabShapeContainer>?
    private var hoverView: NSHostingView<FavoriteTabHoverShape>?

    init(selectedTabBackgroundColor: Color) {
        super.init(frame: .zero, selectedTabBackgroundColor: selectedTabBackgroundColor)

        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.backgroundColor = NSColor.gray.withAlphaComponent(0.2).cgColor
        layer?.borderColor = NSColor.gray.withAlphaComponent(0.4).cgColor
        layer?.borderWidth = 1
        layer?.cornerRadius = 12
    }

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        guard let superview else { return }

        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: superview.topAnchor),
            bottomAnchor.constraint(equalTo: superview.bottomAnchor),
            leadingAnchor.constraint(equalTo: superview.leadingAnchor),
            trailingAnchor.constraint(equalTo: superview.trailingAnchor)
        ])
    }

    public func clearHoverFrame() {
        self.hoverTabFrame = nil
        self.hoverView?.isHidden = true
    }

    public func setHoverFrame(_ frame: NSRect) {
        guard frame != hoverTabFrame else { return }
        hoverTabFrame = frame
        placeHover(frame)
    }

    public func clearActiveFrame() {
        activeTabFrame = nil
        hostingView?.isHidden = true
    }

    /// Public api to set the current tab view frame
    public func setActiveFrame(_ frame: NSRect, animated: Bool) {
        guard frame != activeTabFrame else { return }
        activeTabFrame = frame
        place(frame, animated: animated)
    }

    /// we dont want to click on the BackgroundView we just want to move it
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    @MainActor required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}


// MARK: - Placing
extension FavoritesBackgroundView {
    private func placeHover(_ frame: NSRect) {
        if let hoverView {
            hoverView.isHidden = false
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.3
                ctx.timingFunction = CAMediaTimingFunction(
                    controlPoints: 0.2, 0.8, 0.2, 1.0
                )

                hoverView.animator().frame = frame
            }
        } else {

            let hostingView = NSHostingView(
                rootView: FavoriteTabHoverShape()
            )
            hostingView.sizingOptions = []
            hostingView.frame = frame
            hostingView.layer?.zPosition = 1
            addSubview(hostingView)
            self.hoverView = hostingView
        }
    }

    private func place(_ frame: NSRect, animated: Bool) {
        if let hostingView {
            /// This is if the hostingView has been created before so we animate it if
            /// we need to
            hostingView.isHidden = false
            if animated {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.3
                    ctx.timingFunction = CAMediaTimingFunction(
                        controlPoints: 0.2, 0.8, 0.2, 1.0
                    )

                    hostingView.animator().frame = frame
                }
            } else {
                hostingView.frame = frame
            }
        } else {
            /// This is if the hostingView has never been created before
            /// so we create it and store it
            let vm = FavoriteTabShapeContainerVM(backgroundColor: selectedTabBackgroundColor)
            let hostingView = NSHostingView(
                rootView: FavoriteTabShapeContainer(vm: vm)
            )
            hostingView.sizingOptions = []
            hostingView.frame = frame
            hostingView.layer?.zPosition = 2
            addSubview(hostingView)
            self.hostingView = hostingView
            self.vm = vm
        }
    }

}

// MARK: - SwiftUI
extension FavoritesBackgroundView {
    @Observable
    @MainActor
    fileprivate final class FavoriteTabShapeContainerVM: TopTabBarBackgroundViewModelProviding {
        var backgroundColor: Color

        init(backgroundColor: Color) {
            self.backgroundColor = backgroundColor
        }
    }

    /// This is a wrapper we use on the TabShape so that
    /// we can store it in a `NSHostingView`
    fileprivate struct FavoriteTabShapeContainer: View {

        @Bindable var vm: FavoriteTabShapeContainerVM

        var body: some View {
            RoundedRectangle(cornerRadius: 12)
                .fill(vm.backgroundColor)
                .shadow(
                    color: .black.opacity(0.2),
                    radius: 6,
                    x: -3,
                    y: 3
                )
                .shadow(
                    color: .black.opacity(0.2),
                    radius: 6,
                    x: 3,
                    y: 3
                )
                .ignoresSafeArea()
        }
    }

    fileprivate struct FavoriteTabHoverShape: View {
        var body: some View {
            RoundedRectangle(cornerRadius: 12)
                .fill(.gray.opacity(0.15))
                .ignoresSafeArea()
        }
    }
}
