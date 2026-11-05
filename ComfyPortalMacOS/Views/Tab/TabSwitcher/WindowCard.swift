//
//  WindowCard.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/23/26.
//

import SwiftUI

struct WindowCard: View {

    @Environment(\.colorScheme) private var scheme

    let tab: TabSwitcher.TabSwitch
    let selected: Bool
    let cardHeight: CGFloat
    let selectionNamespace: Namespace.ID

    var paddingAround: CGFloat {
        2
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
            ? AnyShapeStyle(Color.accentColor.opacity(0.1))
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
            WindowPreview(snapshot: tab.image.image)
                .frame(maxWidth: .infinity)
                .frame(height: cardHeight)
                .clipShape(shape)
        }
        .padding(paddingAround)
        .background {
            shape
                .fill(backgroundColor)
                .overlay {
                    shape
                        .strokeBorder(cardStrokeColor.opacity(selected ? 0 : 1), lineWidth: 1)
                }
                .overlay {
                    if selected {
                        shape
                            .strokeBorder(Color.accentColor, lineWidth: 1.5)
                            .matchedGeometryEffect(
                                id: "selected-border",
                                in: selectionNamespace,
                                properties: .frame
                            )
                            .transition(.identity)
                    }
                }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("tabSwitcher.tab.\(tab.id)")
        .accessibilityLabel("Tab")
        .accessibilityValue(selected ? "Selected" : "Not selected")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

struct WindowPreview: View {
    let snapshot: NSImage?

    var body: some View {
        GeometryReader { geometry in
            if let snapshot {
                Image(nsImage: snapshot)
                    .resizable()
                    .scaledToFill()
                    .frame(
                        width: geometry.size.width,
                        height: geometry.size.height
                    )
                    .clipped()
            } else {
                Rectangle()
                    .fill(Color.secondary.opacity(0.15))
            }
        }
    }
}
