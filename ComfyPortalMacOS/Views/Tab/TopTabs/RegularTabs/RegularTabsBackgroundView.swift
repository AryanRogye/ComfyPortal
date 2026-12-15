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
    /// View for the `TabShapeContainer`
    private var hostingView: NSHostingView<TabShapeContainer>?

    init(
        selectedTabBackgroundColor: Color,
        frame: NSRect
    ) {
        super.init(frame: frame, selectedTabBackgroundColor: selectedTabBackgroundColor)
        self.translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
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

    /// we dont want to click on the BackgroundView we just want to move it
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

extension RegularTabsBackgroundView {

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
                        .strokeBorder(
                            LinearGradient(
                                stops: [
                                    .init(color: .white.opacity(0.4), location: 0),
                                    .init(color: .white.opacity(0.35), location: 0.1),
                                    .init(color: .white.opacity(0.3), location: 0.2),
                                    .init(color: .clear, location: 1)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.5
                        )
                }
            /// One tight shadow that just separates the tab's edge from its neighbors.
            /// Kept small on purpose: the tab merges into the bar below, so a big
            /// soft shadow makes it look like a floating card and bleeds downward.
            /// At radius 2 the bottom leak is only ~2pt and blends into the bar.
                .shadow(color: .black.opacity(0.25), radius: 2, x: 0, y: 0)
            /// Cut off the ~2pt of shadow below the tab's bottom edge. Normally it
            /// blends into the bar, but in split view it lands on the gap between
            /// panes and shows up as a line.
            /// Wide on the sides and top so the outline shadow there is untouched
            /// (the flared feet sit 17pt outside the frame).
                .mask {
                    Rectangle()
                        .padding(.horizontal, -40)
                        .padding(.top, -20)
                }
                .ignoresSafeArea()
        }
    }
}
