//
//  TabSwitcherView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/22/26.
//

import SwiftUI

struct TabSwitcherView: View {

    @Environment(\.colorScheme) private var colorScheme

    private var theme: Constants.Theme {
        Constants.Theme(colorScheme)
    }

    @Bindable var tabManager: TabManager

    /// Spacing Around All Windows
    var spacingAround: CGFloat { 6 }

    /// Spacing Windows Vertically and Horizontally
    var spacing: CGFloat { 0 }

    /// Card WxH
    var cardWidth: CGFloat { 205 }
    var cardHeight: CGFloat { 165 }

    var columns: [GridItem] {
        [
            GridItem(
                .adaptive(minimum: cardWidth),
                spacing: spacing
            )
        ]
    }

    @Namespace private var selectionAnimation

    var body: some View {
        LazyVGrid(columns: columns, spacing: 0) {
            ForEach(
                Array(tabManager.tabSwitcher.tabsSwitchedTo.enumerated()),
                id: \.offset
            ) { index, tab in
                WindowCard(
                    tab: tab,
                    selected: tabManager.tabSwitcher.tabSwitcherIndex == index,
                    cardHeight: cardHeight,
                    selectionNamespace: selectionAnimation
                )
                .accessibilityLabel("Tab \(index + 1) of \(tabManager.tabSwitcher.tabsSwitchedTo.count)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("tabSwitcher")
        .accessibilityLabel("Tab switcher, \(tabManager.tabSwitcher.tabsSwitchedTo.count) tabs")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 22)
                .fill(.black)
        }
        .padding(300)
    }
}

struct WindowCard: View {

    @Environment(\.colorScheme) private var scheme

    let tab: TabSwitcher.TabSwitch
    let selected: Bool
    let cardHeight: CGFloat
    let selectionNamespace: Namespace.ID

    /// 1/5 goes to the top
    var topHeight: CGFloat {
        cardHeight * 0.15
    }

    /// 4/5 goes to the bottom
    var bottomHeight: CGFloat {
        cardHeight * 0.85
    }

    var paddingAround: CGFloat {
        6
    }

    var spacingBetween: CGFloat {
        2
    }

    var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 13)
    }

    var backgroundColor: AnyShapeStyle {
        (selected
            /// Selected Background
            ? AnyShapeStyle(Color.accentColor.opacity(0.2))
            /// Not Selected Background
            : (scheme == .dark
                /// Dark Background
                ? AnyShapeStyle(.black.opacity(0.2))
                /// Light Background
                : AnyShapeStyle(.regularMaterial)))
    }

    var cardStrokeColor: Color {
        /// If selected then show accent color
        (selected
            ? Color.accentColor
            : (scheme == .dark
                /// if dark mode show black border
                ? Color.black.opacity(0.2)
                /// if light mode show dark border but lighter
                : Color.black.opacity(0.1)))
    }

    var body: some View {
        VStack(spacing: spacingBetween) {
            /// Bottom Area
            WindowPreview(snapshot: tab.image)
                .frame(
                    maxWidth: .infinity,
                    maxHeight: .infinity
                )
                .clipShape(shape)
        }
        .padding(paddingAround)
        /// This is height so we can force it
        .frame(height: cardHeight, alignment: .top)
        .background {
            shape
                .fill(backgroundColor)
                .overlay {
                    if selected {
                        shape
                            .stroke(
                                .white.opacity(0.9),
                                lineWidth: 1
                            )
                            .blur(radius: 20)
                            .matchedGeometryEffect(
                                id: "selected-glow",
                                in: selectionNamespace
                            )
                    }
                }
                .overlay {
                    if selected {
                        shape
                            .stroke(
                                Color.accentColor,
                                lineWidth: 1.5
                            )
                            .matchedGeometryEffect(
                                id: "selected-border",
                                in: selectionNamespace
                            )
                    } else {
                        shape
                            .stroke(
                                cardStrokeColor,
                                lineWidth: 1.5
                            )
                    }
                }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("tabSwitcher.tab.\(tab.id)")
        .accessibilityLabel("Tab")
        .accessibilityValue(selected ? "Selected" : "Not selected")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
        //        .animation(.snappy, value: selected)
    }
}

struct WindowPreview: View {
    let snapshot: NSImage?

    var body: some View {
        if let snapshot {
            Image(nsImage: snapshot)
                .resizable()
        } else {
            Rectangle()
                .fill(Color.secondary)
        }
    }
}

#Preview {

    @Previewable @Namespace var nm

    var columns: [GridItem] {
        [
            GridItem(
                .adaptive(minimum: cardWidth),
                spacing: spacing
            )
        ]
    }

    let tabs: [TabSwitcher.TabSwitch] = [
        .init(id: UUID(), type: .pinned),
        .init(id: UUID(), type: .pinned),
        .init(id: UUID(), type: .pinned),
        .init(id: UUID(), type: .pinned),
        .init(id: UUID(), type: .pinned),
        .init(id: UUID(), type: .pinned),
    ]

    let cardWidth: CGFloat = 160
    let cardHeight: CGFloat = 150

    var spacing: CGFloat { 0 }


    LazyVGrid(columns: columns, spacing: 0) {
        ForEach(tabs, id: \.id) { tab in
            WindowCard(tab: tab, selected: false, cardHeight: cardHeight, selectionNamespace: nm)
                .border(.red)
        }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background {
        RoundedRectangle(cornerRadius: 22)
            .fill(.black)
    }
}
