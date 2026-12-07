//
//  PinnedBackgroundTabView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/19/26.
//

import AppKit
import SwiftUI

final class PinnedTabsBackgroundView: TopTabBarBackgroundProviding {

    static let cornerRadius: CGFloat = 14

    @Observable
    @MainActor
    fileprivate final class PinnedTabShapeContainerVM: TopTabBarBackgroundViewModelProviding {
        var backgroundColor: Color

        init(backgroundColor: Color) {
            self.backgroundColor = backgroundColor
        }
    }

    /// This is a wrapper we use on the TabShape so that
    /// we can store it in a `NSHostingView`
    fileprivate struct PinnedTabShapeContainer: View {

        @Bindable var vm: PinnedTabShapeContainerVM

        var body: some View {
            RoundedRectangle(cornerRadius: PinnedTabsBackgroundView.cornerRadius)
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

    fileprivate struct PinnedTabHoverShape: View {
        var body: some View {
            RoundedRectangle(cornerRadius: PinnedTabsBackgroundView.cornerRadius)
                .fill(.gray.opacity(0.15))
                .ignoresSafeArea()
        }
    }

    /// View for the `TabShapeContainer`
    private var hostingView: NSHostingView<PinnedTabShapeContainer>?
    private var hoverView: NSHostingView<PinnedTabHoverShape>?

    init(
        selectedTabBackgroundColor: Color
    ) {
        super.init(frame: .zero, selectedTabBackgroundColor: selectedTabBackgroundColor)

        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true

        updateAppearance()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateAppearance()
    }

    private func updateAppearance() {
        let isDarkMode = effectiveAppearance.bestMatch(
            from: [.darkAqua, .aqua]
        ) == .darkAqua

        let theme = Constants.Theme(isDarkMode ? .dark : .light)

        layer?.backgroundColor = NSColor(
            theme.pinnedBackgroundColor
        ).cgColor

        layer?.borderColor = NSColor(
            theme.pinnedBackgroundStrokeColor
        ).cgColor

        layer?.borderWidth = 0.5
        layer?.cornerRadius = PinnedTabsBackgroundView.cornerRadius
    }

    @MainActor required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// we set its bounds to constraint to the `TopTabBarView`
    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        guard let superview else { return }

        let inset = PinnedTabLayoutMath.verticalInset
        let shift = PinnedTabLayoutMath.extraTopInset
        let extraBottomInset = PinnedTabLayoutMath.extraBottomInset

        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: superview.topAnchor, constant: inset + shift),
            bottomAnchor.constraint(equalTo: superview.bottomAnchor, constant: -(inset - shift + extraBottomInset)),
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
                rootView: PinnedTabHoverShape()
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
            let vm = PinnedTabShapeContainerVM(backgroundColor: selectedTabBackgroundColor)
            let hostingView = NSHostingView(
                rootView: PinnedTabShapeContainer(vm: vm)
            )
            hostingView.sizingOptions = []
            hostingView.frame = frame
            hostingView.layer?.zPosition = 2
            addSubview(hostingView)
            self.hostingView = hostingView
            self.vm = vm
        }
    }

    /// we dont want to click on the BackgroundView we just want to move it
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
