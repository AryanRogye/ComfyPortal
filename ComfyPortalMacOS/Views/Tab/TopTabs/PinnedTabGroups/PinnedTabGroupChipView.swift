//
//  PinnedTabGroupChipView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/2/26.
//

import AppKit
import SwiftUI

/// The colored, named pill that stands for a pinned group in the top bar.
/// Clicking it toggles the group, hovering a collapsed group asks the bar to
/// show the group's tabs in a floating panel.
final class PinnedTabGroupChipView: NSView {

    @Observable
    @MainActor
    fileprivate final class ChipVM {
        var name: String
        var color: Color
        var isExpanded: Bool
        var containsActiveTab: Bool
        var isDropTarget: Bool = false
        var isHovered: Bool = false

        init(name: String, color: Color, isExpanded: Bool, containsActiveTab: Bool) {
            self.name = name
            self.color = color
            self.isExpanded = isExpanded
            self.containsActiveTab = containsActiveTab
        }
    }

    fileprivate struct ChipRoot: View {
        @Bindable var vm: ChipVM

        var body: some View {
            RoundedRectangle(cornerRadius: 10)
                .fill(vm.color.opacity(vm.isExpanded || vm.isHovered || vm.isDropTarget ? 0.95 : 0.7))
                .overlay {
                    /// a collapsed group hides the active tab, so the ring says it's in here
                    if vm.isDropTarget || (vm.containsActiveTab && !vm.isExpanded) {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(Color.primary.opacity(vm.isDropTarget ? 0.8 : 0.45), lineWidth: 1.5)
                    }
                }
                .overlay {
                    Text(vm.name)
                        .font(.system(size: PinnedTabGroupLayoutMath.chipFontSize, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .foregroundStyle(.black.opacity(0.8))
                        .padding(.horizontal, PinnedTabGroupLayoutMath.chipTextPadding)
                }
                .scaleEffect(vm.isDropTarget ? 1.06 : 1)
                .animation(.snappy(duration: 0.15), value: vm.isDropTarget)
                .animation(.smooth(duration: 0.1), value: vm.isHovered)
                .ignoresSafeArea()
        }
    }

    let groupID: UUID
    private let vm: ChipVM
    private let hostingView: NSHostingView<ChipRoot>

    private let onClick: (UUID) -> Void
    private let onHoverChanged: (UUID, Bool) -> Void
    private let onMakeMenu: (UUID) -> NSMenu?

    init(
        group: PinnedTabGroup,
        containsActiveTab: Bool,
        onClick: @escaping (UUID) -> Void,
        onHoverChanged: @escaping (UUID, Bool) -> Void,
        onMakeMenu: @escaping (UUID) -> NSMenu?
    ) {
        self.groupID = group.id
        self.onClick = onClick
        self.onHoverChanged = onHoverChanged
        self.onMakeMenu = onMakeMenu

        let vm = ChipVM(
            name: group.name,
            color: group.color.color,
            isExpanded: group.isExpanded,
            containsActiveTab: containsActiveTab
        )
        self.vm = vm
        self.hostingView = NSHostingView(rootView: ChipRoot(vm: vm))

        super.init(frame: .zero)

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

        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityIdentifier("browser.pinnedTabGroup")
    }

    required init?(coder: NSCoder) {
        fatalError("Not Yet Implemented")
    }

    /// Update only what changed so Observation doesn't invalidate for nothing
    func update(group: PinnedTabGroup, containsActiveTab: Bool) {
        if vm.name != group.name { vm.name = group.name }
        if vm.color != group.color.color { vm.color = group.color.color }
        if vm.isExpanded != group.isExpanded { vm.isExpanded = group.isExpanded }
        if vm.containsActiveTab != containsActiveTab { vm.containsActiveTab = containsActiveTab }
    }

    func setDropTarget(_ isDropTarget: Bool) {
        if vm.isDropTarget != isDropTarget { vm.isDropTarget = isDropTarget }
    }

    override func mouseDown(with event: NSEvent) {
        onClick(groupID)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func viewWillMove(toSuperview newSuperview: NSView?) {
        if newSuperview == nil, vm.isHovered {
            vm.isHovered = false
            onHoverChanged(groupID, false)
        }
        super.viewWillMove(toSuperview: newSuperview)
    }
}

// MARK: - Hover Related
extension PinnedTabGroupChipView {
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

    override func mouseEntered(with event: NSEvent) {
        /// a tab drag shows its own feedback through `setDropTarget`
        guard NSEvent.pressedMouseButtons & 1 == 0 else { return }
        vm.isHovered = true
        onHoverChanged(groupID, true)
    }

    override func mouseExited(with event: NSEvent) {
        guard vm.isHovered else { return }
        vm.isHovered = false
        onHoverChanged(groupID, false)
    }
}

// MARK: - Context Menu
extension PinnedTabGroupChipView {
    override func menu(for event: NSEvent) -> NSMenu? {
        onMakeMenu(groupID)
    }
}

// MARK: - Accessibility
extension PinnedTabGroupChipView {
    override func accessibilityLabel() -> String? {
        vm.name
    }

    override func isAccessibilityExpanded() -> Bool {
        vm.isExpanded
    }

    override func accessibilityPerformPress() -> Bool {
        onClick(groupID)
        return true
    }
}
