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

    /// 1/5 goes to the top
    var topHeight: CGFloat {
        cardHeight * 0.15
    }

    /// 4/5 goes to the bottom
    var bottomHeight: CGFloat {
        cardHeight * 0.85
    }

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
                .aspectRatio(16 / 10, contentMode: .fit)
                .clipShape(shape)
        }
        .padding(paddingAround)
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
        .animation(.snappy(duration: 0.3, extraBounce: 0.1), value: selected)
    }
}

struct WindowPreview: View {
    let snapshot: NSImage?

    var body: some View {
        GeometryReader { geometry in
            if let snapshot {
                Image(nsImage: snapshot)
                    .resizable()
                    .scaledToFit()
                    .frame(
                        width: geometry.size.width,
                        height: geometry.size.height
                    )
            } else {
                Rectangle()
                    .fill(Color.secondary.opacity(0.15))
            }
        }
    }
}
