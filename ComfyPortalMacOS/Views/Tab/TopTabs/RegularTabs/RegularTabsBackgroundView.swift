//
//  BackgroundTabView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/15/26.
//

import AppKit
import SwiftUI

/// This is the background that will hold the tabshape and animate it
/// towards the currently selected tab frame
final class RegularTabsBackgroundView: TopTabBarBackgroundProviding {

    @Observable
    @MainActor
    fileprivate final class TabShapeContainerVM: TopTabBarBackgroundViewModelProviding {
        var backgroundColor: Color

        init(backgroundColor: Color) {
            self.backgroundColor = backgroundColor
        }
    }

    /// This is a wrapper we use on the TabShape so that
    /// we can store it in a `NSHostingView`
    fileprivate struct TabShapeContainer: View {

        @Bindable var vm: TabShapeContainerVM

        var body: some View {
            TabShape()
                .fill(vm.backgroundColor)
                .overlay {
                    TabShape()
                        .strokeBorder(.white, lineWidth: 1)
                        .mask {
                            LinearGradient(
                                stops: [
                                    .init(color: .white.opacity(0.25), location: 0),
                                    .init(color: .white.opacity(0.2), location: 0.3),
                                    .init(color: .white.opacity(0.1), location: 0.5),
                                    .init(color: .clear, location: 1)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }
                }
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

    fileprivate struct TabHoverShape: View {
        var body: some View {
            TabShape()
                .fill(.gray.opacity(0.15))
                .ignoresSafeArea()
        }
    }

    /// View for the `TabShapeContainer`
    private var hostingView: NSHostingView<TabShapeContainer>?
    private var hoverView: NSHostingView<TabHoverShape>?

    init(
        selectedTabBackgroundColor: Color,
        frame: NSRect
    ) {
        super.init(frame: frame, selectedTabBackgroundColor: selectedTabBackgroundColor)
        self.translatesAutoresizingMaskIntoConstraints = false
    }

    @MainActor required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// we set its bounds to constraint to the `TopTabBarView`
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
                rootView: TabHoverShape()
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
            let vm = TabShapeContainerVM(backgroundColor: selectedTabBackgroundColor)
            let hostingView = NSHostingView(
                rootView: TabShapeContainer(vm: vm)
            )
            hostingView.sizingOptions = []
            hostingView.frame = frame
            hostingView.layer?.zPosition = 2
            addSubview(hostingView)
            self.hostingView = hostingView
            self.vm = vm
        }
    }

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

//    /// make sure that when mouse is in this area it doesnt move the window
//    override func mouseEntered(with event: NSEvent) {
//        window?.isMovable = false
//    }
//
//    /// make sure that when the mouse is off the area it doesnt move the window
//    override func mouseExited(with event: NSEvent) {
//        window?.isMovable = true
//    }

    /// we dont want to click on the BackgroundView we just want to move it
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
