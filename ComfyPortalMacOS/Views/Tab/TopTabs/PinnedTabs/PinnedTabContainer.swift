//
//  PinnedContainerTab.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/19/26.
//

import AppKit
import SwiftUI
import Defaults

final class PinnedTabContainer: NSView {

    /// Information the SwiftUI View needs to update its flags for the `TabRowRoot`
    @Observable
    @MainActor
    fileprivate class TabRowRootVM {
        let tab: PinnedTab
        var isActive: Bool
        var tabCount: Int
        var iconColor: Color?
        var faviconService: FaviconService
        var selectedBackgroundColor: Color
        var isDragging: Bool
        var onCloseTab: (any Tab) -> Void

        public init(
            tab: PinnedTab,
            isActive: Bool,
            tabCount: Int,
            iconColor: Color?,
            faviconService: FaviconService,
            selectedBackgroundColor: Color,
            isDragging: Bool,
            onCloseTab: @escaping (any Tab) -> Void
        ) {
            self.tab = tab
            self.isActive = isActive
            self.tabCount = tabCount
            self.iconColor = iconColor
            self.faviconService = faviconService
            self.selectedBackgroundColor = selectedBackgroundColor
            self.isDragging = isDragging
            self.onCloseTab = onCloseTab
        }
    }

    /// This is a wrapper we use on the NSTabRow so that
    /// we can store it in a `NSHostingView`
    private struct NSTabRowRoot: View {

        @Bindable var vm: TabRowRootVM

        var body: some View {
            NSTabRow(
                tab: vm.tab,
                isActive: vm.isActive,
                isDisabled: vm.tabCount == 1,
                color: vm.iconColor,
                faviconService: vm.faviconService,
                onCloseTab: vm.onCloseTab,
                backgroundColor: vm.selectedBackgroundColor,
                useColorOnTabIcon: true
            )
            .background {
                if vm.isDragging {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(vm.selectedBackgroundColor)
                }
            }
            .opacity(vm.tab.isHibernated ? 0.7 : 1)
            .ignoresSafeArea()
        }
    }

    private let vm: TabRowRootVM
    private let hostingView: NSHostingView<NSTabRowRoot>

    private let onBeginDrag: (NSEvent) -> Void

    private let tab: any Tab
    private let onClick: (any Tab) -> Void
    private let onHibernate: (any Tab) -> Void
    private let onUnPinTab: (any Tab) -> Void
    private let onSplitTab: (any Tab) -> Void
    private let onDuplicateTab: (any Tab) -> Void
    private let onReturnToPinned: (any Tab) -> Void

    /// Hover Information
    /// when we hover over a a tab for > 0.5 seconds we'll show info about the tab
    private let onHoverAreaForTab: (HoverTabInfo?) -> Void
    private var hoverTask: Task<Void, Never>?
    private var isPreviewVisible = false

    /// Drag File Information
    private var dragTask: Task<Void, Never>?
    private var isDraggingFile: Bool = false

    private let onHover: (Bool, NSRect) -> Void

    init(
        tab: PinnedTab,
        tabCount: Int,
        isActive: Bool,
        iconColor: Color?,
        selectedBackgroundColor: Color,
        faviconService: FaviconService,
        onCloseTab: @escaping (any Tab) -> Void,
        onClick: @escaping (any Tab) -> Void,
        onHover: @escaping (Bool, NSRect) -> Void,
        onHoverAreaForTab: @escaping (HoverTabInfo?) -> Void,
        onHibernate: @escaping (any Tab) -> Void,
        onUnPinTab: @escaping (any Tab) -> Void,
        onBeginDrag: @escaping (NSEvent) -> Void,
        onSplitTab: @escaping (any Tab) -> Void,
        onDuplicateTab: @escaping (any Tab) -> Void,
        onReturnToPinned: @escaping (any Tab) -> Void,
        frame: NSRect
    ) {
        self.tab = tab
        self.onClick = onClick
        self.onHover = onHover
        self.onHibernate = onHibernate
        self.onUnPinTab = onUnPinTab
        self.onHoverAreaForTab = onHoverAreaForTab
        self.onBeginDrag = onBeginDrag
        self.onSplitTab = onSplitTab
        self.onDuplicateTab = onDuplicateTab
        self.onReturnToPinned = onReturnToPinned

        let vm = TabRowRootVM(
            tab: tab, isActive: isActive, tabCount: tabCount,
            iconColor: iconColor, faviconService: faviconService,
            selectedBackgroundColor: selectedBackgroundColor,
            isDragging: false,
            onCloseTab: onCloseTab
        )
        self.vm = vm
        self.hostingView = NSHostingView(rootView: NSTabRowRoot(vm: vm))

        super.init(frame: frame)

        vm.onCloseTab = { [weak self] tab in
            self?.cancelHover()
            onCloseTab(tab)
        }

        wantsLayer = true

        hostingView.sizingOptions = []
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hostingView)
        NSLayoutConstraint.activate([
            hostingView.topAnchor.constraint(equalTo: topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: bottomAnchor),
            hostingView.leadingAnchor.constraint(equalTo: leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        /// Accessibility related
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        setAccessibilityIdentifier("browser.tab")

        /// Register drag for file's
        registerForDraggedTypes([.fileURL])
    }

    override func viewWillMove(toSuperview newSuperview: NSView?) {
        if newSuperview == nil {
            cancelHover()
            cancelTabSwitch()
        }

        super.viewWillMove(toSuperview: newSuperview)
    }

    func cancelHover() {
        hoverTask?.cancel()
        hoverTask = nil
        isPreviewVisible = false
        onHoverAreaForTab(nil)
    }

    /// Update only what changed so Observation doesn't invalidate for nothing
    func update(isActive: Bool, tabCount: Int, iconColor: Color?, selectedBackgroundColor: Color) {
        if vm.isActive != isActive { vm.isActive = isActive }
        if vm.tabCount != tabCount { vm.tabCount = tabCount }
        if vm.iconColor != iconColor { vm.iconColor = iconColor }
        if vm.selectedBackgroundColor != selectedBackgroundColor { vm.selectedBackgroundColor = selectedBackgroundColor }
    }

    /// Clicking on the tab
    override func mouseDown(with event: NSEvent) {
        onClick(tab)
        onBeginDrag(event)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }

    /// Updates the drag values
    func isDragging(_ value: Bool, selectedTabBackgroundColor: Color) {
        if vm.isDragging != value {
            vm.isDragging = value
            vm.selectedBackgroundColor = selectedTabBackgroundColor
        }
    }
}

// MARK: - Dragging Related
extension PinnedTabContainer {
    override func draggingEntered(
        _ sender: any NSDraggingInfo
    ) -> NSDragOperation {
        scheduleTabSwitch()
        return []
    }

    override func draggingEnded(
        _ sender: any NSDraggingInfo
    ) {
        cancelTabSwitch()
    }

    override func draggingExited(
        _ sender: (any NSDraggingInfo)?
    ) {
        cancelTabSwitch()
    }

    private func scheduleTabSwitch() {
        AppLogging[.tabBehavior].log("Scheduled Tab Switch")
        isDraggingFile = true
        dragTask?.cancel()
        cancelHover()
        dragTask = Task {
            try? await Task.sleep(for: .seconds(0.5))
            if Task.isCancelled { return }
            onClick(tab)
            AppLogging[.tabBehavior].log("Switched To Tab From Drag")
        }
    }

    private func cancelTabSwitch() {
        AppLogging[.tabBehavior].log("Cancelled Tab Switch From Drag")
        isDraggingFile = false
        dragTask?.cancel()
    }
}

// MARK: - Hover Related
extension PinnedTabContainer {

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
        guard !vm.isDragging else { return }
        guard !isDraggingFile else { return }

        onHover(true, frame)

        guard let hoverTime = Defaults[.tabHoverTime].value else { return }
        if tab.webViewModel.isHibernated || tab.webViewModel.isShowingNewTabPage || tab.webViewModel.isShowingWhatsNewPage {
            return
        }

        hoverTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(hoverTime))
            guard !Task.isCancelled else { return }
            guard !vm.isDragging else { return }
            guard !isDraggingFile else { return }
            isPreviewVisible = true
            let tabBottom = CGPoint(
                x: bounds.midX,
                y: isFlipped ? bounds.maxY : bounds.minY
            )
            let point = convert(tabBottom, to: nil)
            onHoverAreaForTab(.init(tab: tab, point: point))
        }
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

// MARK: - Context Menu
extension PinnedTabContainer {
    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()

        let split = NSMenuItem(
            title: "Split Tab",
            action: #selector(splitTab),
            keyEquivalent: ""
        )
        let hibernate = NSMenuItem(
            title: "Hibernate",
            action: #selector(hibernate),
            keyEquivalent: ""
        )
        let duplicateTab = NSMenuItem(
            title: "Duplicate",
            action: #selector(duplicateTab),
            keyEquivalent: ""
        )
        let pinTab = NSMenuItem (
            title: "UnPin Tab",
            action: #selector(unPinTab),
            keyEquivalent: ""
        )
        let returnToPinned: NSMenuItem? = (tab as? PinnedTab).flatMap { pinned in
            pinned.initialUrl != pinned.webViewModel.currentURL
            ? NSMenuItem(
                title: "Return To Pinned",
                action: #selector(returnToPinned),
                keyEquivalent: ""
            )
            : nil
        }

        [split, hibernate, duplicateTab, pinTab, returnToPinned].compactMap { $0 }.forEach {
            $0.target = self
            menu.addItem($0)
        }
        return menu
    }

    @objc private func hibernate() { onHibernate(tab) }
    @objc private func unPinTab() { onUnPinTab(tab) }
    @objc private func splitTab() { onSplitTab(tab) }
    @objc private func duplicateTab() { onDuplicateTab(tab) }
    @objc private func returnToPinned() { onReturnToPinned(tab) }
}

// MARK: - Accessibility
/// Accessibility Related
/// this is for MacOS UI Testing
extension PinnedTabContainer {
    override func accessibilityLabel() -> String? {
        tab.webViewModel.pageTitle
    }

    override func isAccessibilitySelected() -> Bool {
        vm.isActive
    }

    override func accessibilityPerformPress() -> Bool {
        onClick(tab)
        return true
    }
}
