//
//  ContainerTab.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/15/26.
//

import AppKit
import SwiftUI
import Defaults

final class RegularTabContainer: NSView {

    /// Information the SwiftUI View needs to update its flags for the `TabRowRoot`
    @Observable
    @MainActor
    fileprivate class TabRowRootVM {
        let tab: any Tab
        var isActive: Bool
        var tabCount: Int
        var iconColor: Color?
        var faviconService: FaviconService
        var isDragging: Bool
        var backgroundColor: Color
        var onCloseTab: (any Tab) -> Void

        public init(
            tab: any Tab,
            isActive: Bool,
            tabCount: Int,
            iconColor: Color?,
            faviconService: FaviconService,
            isDragging: Bool,
            backgroundColor: Color,
            onCloseTab: @escaping (any Tab) -> Void
        ) {
            self.tab = tab
            self.isActive = isActive
            self.tabCount = tabCount
            self.iconColor = iconColor
            self.faviconService = faviconService
            self.isDragging = isDragging
            self.backgroundColor = backgroundColor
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
                backgroundColor: vm.backgroundColor,
                useColorOnTabIcon: true,
                horizontalPadding: 6
            )
            .padding(.bottom, 1)
            .animation(.smooth(duration: 0.1), value: vm.isActive)
            .background {
                if vm.isDragging {
                    TabShape()
                        .fill(vm.backgroundColor)
                }
            }
            .ignoresSafeArea()
        }
    }

    private let vm: TabRowRootVM
    private let hostingView: NSHostingView<NSTabRowRoot>

    private let onBeginDrag: (NSEvent) -> Void

    private var tab: any Tab
    private let onClick: (any Tab) -> Void
    private let onPinTab: (any Tab) -> Void
    private let onSplitTab: (any Tab) -> Void
    private let onUnsplitTab: (any Tab) -> Void
    private let onDuplicateTab: (any Tab) -> Void

    /// Hover Information
    /// when we hover over a a tab for > 0.5 seconds we'll show info about the tab
    private let onHoverAreaForTab: (HoverTabInfo?) -> Void
    private var hoverTask: Task<Void, Never>?
    private var isPreviewVisible = false

    /// Drag File Information
    private var dragTask: Task<Void, Never>?
    private var isDraggingFile: Bool = false

    private let onHover: (Bool, NSRect) -> Void
    public let zPosition: CGFloat = 3

    init(
        tab: any Tab,
        tabCount: Int,
        isActive: Bool,
        iconColor: Color?,
        faviconService: FaviconService,
        isDragging: Bool,
        backgroundColor: Color,
        onCloseTab: @escaping (any Tab) -> Void,
        onClick: @escaping (any Tab) -> Void,
        onHover: @escaping (Bool, NSRect) -> Void,
        onHoverAreaForTab: @escaping (HoverTabInfo?) -> Void,
        onPinTab: @escaping (any Tab) -> Void,
        onSplitTab: @escaping (any Tab) -> Void,
        onUnsplitTab: @escaping (any Tab) -> Void,
        onBeginDrag: @escaping (NSEvent) -> Void,
        onDuplicateTab: @escaping (any Tab) -> Void,
        frame: NSRect
    ) {
        self.tab = tab
        self.onClick = onClick
        self.onHover = onHover
        self.onPinTab = onPinTab
        self.onSplitTab = onSplitTab
        self.onBeginDrag = onBeginDrag
        self.onUnsplitTab = onUnsplitTab
        self.onDuplicateTab = onDuplicateTab
        self.onHoverAreaForTab = onHoverAreaForTab

        let vm = TabRowRootVM(
            tab: tab, isActive: isActive, tabCount: tabCount,
            iconColor: iconColor, faviconService: faviconService,
            isDragging: isDragging,
            backgroundColor: backgroundColor,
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
        layer?.zPosition = zPosition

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

    /// Updates the drag values
    func isDragging(_ value: Bool, selectedTabBackgroundColor: Color) {
        if vm.isDragging != value {
            vm.isDragging = value
            vm.backgroundColor = selectedTabBackgroundColor
        }
    }

    /// Update only what changed so Observation doesn't invalidate for nothing
    func update(tab: any Tab, isActive: Bool, tabCount: Int, iconColor: Color?, selectedBackgroundColor: Color) {
        self.tab = tab
        /// Keeps the favicon's light/dark pick in sync with the page color after the tab was created
        if vm.backgroundColor != selectedBackgroundColor { vm.backgroundColor = selectedBackgroundColor }
        if vm.isActive != isActive { vm.isActive = isActive }
        if vm.tabCount != tabCount { vm.tabCount = tabCount }
        if vm.iconColor != iconColor { vm.iconColor = iconColor }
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
}

// MARK: - Dragging Related
extension RegularTabContainer {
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
extension RegularTabContainer {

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

    func cancelHover() {
        onHover(false, frame)
        hoverTask?.cancel()
        hoverTask = nil
        isPreviewVisible = false
        onHoverAreaForTab(nil)
    }

    /// What happens when we exit hover
    override func mouseExited(with event: NSEvent) {
        cancelHover()
    }

}

// MARK: - Context Menu
extension RegularTabContainer {
    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let isSplit = (tab as? RegularTab)?.split != nil

        let pin: NSMenuItem? = tab.webViewModel.isShowingNewTabPage
        ? nil
        : NSMenuItem(
            title: "Pin Tab",
            action: #selector(pinTab),
            keyEquivalent: ""
        )

        let duplicate: NSMenuItem? = tab.webViewModel.isShowingNewTabPage
        ? nil
        : NSMenuItem(
            title: "Duplicate",
            action: #selector(duplicateTab),
            keyEquivalent: ""
        )

        let split: NSMenuItem? = tab.webViewModel.isShowingNewTabPage
        ? nil
        : NSMenuItem(
            title: isSplit ? "Unsplit" : "Split Tab",
            action: isSplit
            ? #selector(unsplitTab)
            : #selector(splitTab),
            keyEquivalent: ""
        )

        pin?.isEnabled = !isSplit

        [split, duplicate, pin].compactMap { $0 }.forEach {
            $0.target = self
            menu.addItem($0)
        }

        return menu
    }

    @objc private func splitTab() { onSplitTab(tab) }
    @objc private func unsplitTab() { onUnsplitTab(tab) }
    @objc private func pinTab() { onPinTab(tab) }
    @objc private func duplicateTab() { onDuplicateTab(tab) }
}

// MARK: - Accessibility
/// Accessibility Related
/// this is for MacOS UI Testing
extension RegularTabContainer {
    override func accessibilityLabel() -> String? {
        tab.webViewModel.pageTitle
    }

    override func accessibilityValue() -> Any? {
        tab.id.uuidString
    }

    override func isAccessibilitySelected() -> Bool {
        vm.isActive
    }

    override func accessibilityPerformPress() -> Bool {
        onClick(tab)
        return true
    }
}
