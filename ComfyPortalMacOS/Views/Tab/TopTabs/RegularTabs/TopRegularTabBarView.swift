//
//  TopTabBarView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/15/26.
//

import AppKit
import SwiftUI

struct TopBarState {
    var tabs: [any Tab]
    var activeID: WebViewModel.ID?
    var iconColor: Color?
    var selectedTabBackgroundColor: Color
    let faviconService: FaviconService
    let onCloseTab: (any Tab) -> Void
    let onClick: (any Tab) -> Void
    let onPinTab: (any Tab) -> Void
    let onHoverAreaForTab: (HoverTabInfo?) -> Void
}

/// This is the view that holds the Tabs and the the background view
/// it mananges drawing the tabs and moving the background to the area where the tab is
final class TopRegularTabBarView: NSView {

    var state: TopBarState

    private var tabViews: [UUID: RegularContainerTab] = [:]
    private var backgroundTabView: RegularBackgroundTabView?
    private var lastActiveID: WebViewModel.ID?

    init(
        topBarState: TopBarState
    ) {
        self.state = topBarState
        super.init(frame: .zero)

        /// background sets its frame as the entire TopTabBarView's frame, because it has to move left and
        /// right between it
        let background: RegularBackgroundTabView = .init(
            selectedTabBackgroundColor: state.selectedTabBackgroundColor,
            frame: self.bounds
        )

        self.translatesAutoresizingMaskIntoConstraints = false
        addSubview(background)

        setContentHuggingPriority(.defaultHigh, for: .horizontal)
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        self.backgroundTabView = background
    }

    override var intrinsicContentSize: NSSize {
        NSSize(
            width: RegularTabLayoutMath.determineWidthForRegularTabs(
                withCount: state.tabs.count
            ),
            height: NSView.noIntrinsicMetric
        )
    }

    override func layout() {
        super.layout()
        updateTabs()
    }

    override func viewWillMove(toSuperview newSuperview: NSView?) {
        if newSuperview == nil {
            tabViews.values.forEach { $0.cancelHover() }
        }
        super.viewWillMove(toSuperview: newSuperview)
    }

    public func changeTabBackgroundIfNeeded() {
        backgroundTabView?.updateBackgroundColor(backgroundColor: state.selectedTabBackgroundColor)
    }

    /// Fits Tabs in its needed location
    private func updateTabs() {

        /// calculate widths of the count including the selected index
        /// this is because selectedIndex could be in the compact area
        /// and would need to show full width
        let widths = RegularTabLayoutMath.tabWidths(
            availableWidth: bounds.width,
            tabCount: state.tabs.count,
            activeIndex: state.tabs.firstIndex(where: { $0.id == state.activeID })
        )

        /// x starts at the left side
        var x = bounds.minX

        /// seen helps us remove tabs that got removed
        var seen = Set<UUID>()

        /// Height of the tab
        let tabHeight = bounds.height - 5

        var containsActiveTab: Bool = false
        for (i, tab) in state.tabs.enumerated() {

            /// insert into the seen
            seen.insert(tab.id)

            /// create frame, pre determined by the widths array
            let frame = NSRect(
                x: x,
                y: bounds.minY,
                width: widths[i],
                height: tabHeight
            )

            /// x advances by the width
            x += widths[i]

            /// set isActive Flag
            let isActive = tab.id == state.activeID

            /// see if the tab[id] is in the map already, if it is
            /// we just update the ContainerTab
            if let containerTabView = tabViews[tab.id] {
                containerTabView.frame = frame
                containerTabView.update(isActive: isActive, tabCount: state.tabs.count, iconColor: state.iconColor)
            } else {
                /// this would mean this is our first time creating the ContainerTab
                let view = RegularContainerTab(
                    tab: tab,
                    tabCount: state.tabs.count,
                    isActive: isActive,
                    iconColor: state.iconColor,
                    faviconService: state.faviconService,
                    onCloseTab: state.onCloseTab,
                    onClick: state.onClick,
                    onHover: { [weak self] hovering, frame in
                        guard let self else { return }
                        if hovering {
                            self.backgroundTabView?.setHoverFrame(frame)
                        } else {
                            self.backgroundTabView?.clearHoverFrame()
                        }
                    },
                    onHoverAreaForTab: state.onHoverAreaForTab,
                    onPinTab: { [weak self] tab in
                        guard let self else { return }
                        backgroundTabView?.clearHoverFrame()
                        state.onPinTab(tab)
                    },
                    frame: frame
                )

                /// we add it to the heirchy
                addSubview(view)

                /// set it in its map
                tabViews[tab.id] = view
            }

            /// if this current index is active, we tell the backgroundTabView to move
            /// but only animate if it has not been set before
            if isActive {
                containsActiveTab = true
                backgroundTabView?.setActiveFrame(frame, animated: tab.id != lastActiveID)
                lastActiveID = tab.id
            }
        }

        if !containsActiveTab {
            backgroundTabView?.clearActiveFrame()
        }

        /// remove unseen views
        for id in tabViews.keys.filter({ !seen.contains($0) }) {
            tabViews[id]?.removeFromSuperview()
            tabViews[id] = nil
        }
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }
}
