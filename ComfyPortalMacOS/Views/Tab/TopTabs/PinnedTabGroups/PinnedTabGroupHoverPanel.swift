//
//  PinnedTabGroupHoverPanel.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/2/26.
//

import AppKit
import SwiftUI

/// Shows a collapsed group's tabs in a floating panel under its chip.
///
/// The panel stays open while the cursor is on the chip or on the panel, and
/// closes a moment after it leaves both, so the cursor can travel from the chip
/// down into the panel without it closing.
///
/// ```
///  [ (AI) (Dev) (Work) ]
///     +-----------------+
///     | AI              |
///     | [o] ChatGPT     |
///     | [o] Claude      |
///     +-----------------+
/// ```
@MainActor
final class PinnedTabGroupHoverPanelController {

    @Observable
    @MainActor
    fileprivate final class PanelVM {
        var group: PinnedTabGroup?
        var activeID: WebViewModel.ID?
        let faviconService: FaviconService
        var onClick: (any Tab) -> Void = { _ in }
        var onCloseTab: (any Tab) -> Void = { _ in }

        init(faviconService: FaviconService) {
            self.faviconService = faviconService
        }
    }

    static let showDelay: Duration = .milliseconds(350)
    static let hideDelay: Duration = .milliseconds(250)

    private let vm: PanelVM
    private var panel: PinnedTabGroupHoverPanel?
    private var hostingView: FirstMouseHostingView<PinnedTabGroupHoverPanelContent>?

    private var groups: [PinnedTabGroup] = []
    private var activeID: WebViewModel.ID?

    private(set) var shownGroupID: UUID?
    private weak var chipView: NSView?
    private var isCursorInChip = false
    private var isCursorInPanel = false
    private var showTask: Task<Void, Never>?
    private var hideTask: Task<Void, Never>?

    init(
        faviconService: FaviconService,
        onClick: @escaping (any Tab) -> Void,
        onCloseTab: @escaping (any Tab) -> Void
    ) {
        self.vm = PanelVM(faviconService: faviconService)
        vm.onClick = { [weak self] tab in
            self?.close()
            onClick(tab)
        }
        vm.onCloseTab = onCloseTab
    }

    /// Keeps the panel in step with `TabManager`, called from the bar's layout.
    /// Closes the panel if its group was expanded, emptied or removed.
    func update(groups: [PinnedTabGroup], activeID: WebViewModel.ID?) {
        self.groups = groups
        self.activeID = activeID

        guard let shownGroupID else { return }
        guard let group = groups.first(where: { $0.id == shownGroupID }),
              !group.isExpanded,
              !group.tabs.isEmpty else {
            close()
            return
        }

        if vm.activeID != activeID { vm.activeID = activeID }
        if vm.group?.tabs.map(\.id) != group.tabs.map(\.id) || vm.group?.name != group.name || vm.group?.color != group.color {
            vm.group = group
            resizeAndPlacePanel()
        }
    }

    func chipHoverChanged(groupID: UUID, isInside: Bool, chip: NSView) {
        if isInside {
            isCursorInChip = true
            chipView = chip
            hideTask?.cancel()
            showTask?.cancel()

            guard shownGroupID != groupID else { return }

            /// moving from one group's chip to the next swaps the panel right away
            if shownGroupID != nil {
                show(groupID: groupID)
                return
            }

            showTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: Self.showDelay)
                guard let self, !Task.isCancelled, self.isCursorInChip else { return }
                self.show(groupID: groupID)
            }
        } else {
            isCursorInChip = false
            showTask?.cancel()
            scheduleHide()
        }
    }

    func close() {
        showTask?.cancel()
        hideTask?.cancel()
        isCursorInPanel = false
        shownGroupID = nil
        guard let panel else { return }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
    }
}

// MARK: - Showing And Hiding
extension PinnedTabGroupHoverPanelController {

    private func show(groupID: UUID) {
        guard let group = groups.first(where: { $0.id == groupID }),
              !group.isExpanded,
              !group.tabs.isEmpty,
              let parentWindow = chipView?.window else { return }

        vm.group = group
        vm.activeID = activeID
        shownGroupID = groupID

        let panel = self.panel ?? makePanel()
        resizeAndPlacePanel()

        if panel.parent == nil {
            parentWindow.addChildWindow(panel, ordered: .above)
        }
        panel.orderFront(nil)
    }

    private func scheduleHide() {
        hideTask?.cancel()
        hideTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.hideDelay)
            guard let self, !Task.isCancelled, !self.isCursorInChip, !self.isCursorInPanel else { return }
            self.close()
        }
    }

    /// Sizes the panel to its content and puts it just under the chip
    private func resizeAndPlacePanel() {
        guard let panel, let hostingView, let chipView, let window = chipView.window else { return }

        let size = hostingView.fittingSize
        let chipRectInScreen = window.convertToScreen(chipView.convert(chipView.bounds, to: nil))
        let frame = NSRect(
            x: chipRectInScreen.minX,
            y: chipRectInScreen.minY - size.height - 6,
            width: size.width,
            height: size.height
        )
        panel.setFrame(frame, display: true)
        panel.invalidateShadow()
    }

    private func makePanel() -> PinnedTabGroupHoverPanel {
        let panel = PinnedTabGroupHoverPanel()
        let hostingView = FirstMouseHostingView(rootView: PinnedTabGroupHoverPanelContent(vm: vm))
        hostingView.sizingOptions = []

        let trackingView = PanelHoverTrackingView { [weak self] isInside in
            guard let self else { return }
            self.isCursorInPanel = isInside
            if isInside {
                self.hideTask?.cancel()
            } else {
                self.scheduleHide()
            }
        }
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        trackingView.addSubview(hostingView)
        NSLayoutConstraint.activate([
            hostingView.topAnchor.constraint(equalTo: trackingView.topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: trackingView.bottomAnchor),
            hostingView.leadingAnchor.constraint(equalTo: trackingView.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: trackingView.trailingAnchor)
        ])
        panel.contentView = trackingView

        self.panel = panel
        self.hostingView = hostingView
        return panel
    }
}

// MARK: - Panel Window
/// Borderless panel that never takes key, so the web view keeps focus
final class PinnedTabGroupHoverPanel: NSPanel {
    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = true
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// The panel is never key, so its first click has to reach SwiftUI directly
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Reports the cursor entering and leaving the panel. An AppKit tracking area
/// with `.activeAlways` works in a window that is never key.
private final class PanelHoverTrackingView: NSView {
    private let onHoverChanged: (Bool) -> Void

    init(onHoverChanged: @escaping (Bool) -> Void) {
        self.onHoverChanged = onHoverChanged
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    override func mouseEntered(with event: NSEvent) { onHoverChanged(true) }
    override func mouseExited(with event: NSEvent) { onHoverChanged(false) }
}

// MARK: - Panel Content
struct PinnedTabGroupHoverPanelContent: View {

    @Bindable fileprivate var vm: PinnedTabGroupHoverPanelController.PanelVM
    @State private var hoveredTabID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let group = vm.group {
                HStack(spacing: 6) {
                    Circle()
                        .fill(group.color.color)
                        .frame(width: 8, height: 8)
                    Text(group.name)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 8)
                .frame(height: 22)

                ForEach(group.tabs) { tab in
                    NSTabRow(
                        tab: tab,
                        isActive: tab.id == vm.activeID,
                        isDisabled: false,
                        color: nil,
                        faviconService: vm.faviconService,
                        onCloseTab: vm.onCloseTab
                    )
                    .frame(height: 28)
                    .background {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.primary.opacity(
                                tab.id == vm.activeID ? 0.12 : hoveredTabID == tab.id ? 0.06 : 0
                            ))
                    }
                    .opacity(tab.isHibernated ? 0.6 : 1)
                    .contentShape(.rect)
                    .onTapGesture { vm.onClick(tab) }
                    .onHover { isHovering in
                        if isHovering {
                            hoveredTabID = tab.id
                        } else if hoveredTabID == tab.id {
                            hoveredTabID = nil
                        }
                    }
                }
            }
        }
        .padding(6)
        .frame(width: 240, alignment: .topLeading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(.gray.opacity(0.2), lineWidth: 1)
        }
    }
}
