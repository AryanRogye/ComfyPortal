//
//  FloatingOverlayPanel.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/11/26.
//


import SwiftUI

/// Floating panel used to host search and launcher overlay content.
///
/// Example:
///     `FloatingOverlayPanel { SearchSuggestionsList(...) }` renders the
///     shared white panel used by the top-bar search popup.
struct FloatingOverlayPanel<Content: View, Label: View>: View {
    
    var useDividerPadding: Bool = false
    var overlayHeight: CGFloat = 172
    @ViewBuilder var content: () -> Content
    @ViewBuilder var label: () -> Label
    
    /// Shape of Overlay
    var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 12)
    }
    
    /// Overlay Stroke Color
    var strokeColor: Color {
        Color.black.opacity(0.06)
    }
    
    /// Overlay Shadow Color
    var shadowColor: Color {
        Color.black.opacity(0.14)
    }
    
    /// Padding Inset
    var overlayHorizontalInset: CGFloat {
        8
    }
    
    var body: some View {
        ZStack(alignment: .top) {
            shape
                .fill(.white)
                .shadow(
                    color: shadowColor,
                    radius: 16,
                    x: 0, y: 8
                )
                .overlay {
                    shape
                        .stroke(
                            strokeColor,
                            lineWidth: 1
                        )
                }
                .allowsHitTesting(false)
            
            VStack(spacing: 0) {
                content()
                    .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity)
        .frame(height: overlayHeight)
        .padding(.horizontal, overlayHorizontalInset)
    }
}

extension FloatingOverlayPanel where Label == EmptyView {
    
    /// Builds the overlay when there is no custom label content.
    ///
    /// Example:
    ///     `FloatingOverlayPanel { SearchSuggestionsList(...) }` uses this
    ///     initializer and stores `EmptyView` for the unused label slot.
    init(overlayHeight: CGFloat = 172, @ViewBuilder content: @escaping () -> Content) {
        self.overlayHeight = overlayHeight
        self.content = content
        self.label = { EmptyView() }
    }
}

extension FloatingOverlayPanel where Content == EmptyView, Label == EmptyView {
    
    /// Builds an empty overlay shell for layout previews.
    ///
    /// Example:
    ///     `FloatingOverlayPanel()` renders the overlay background and divider
    ///     without suggestion rows.
    init() {
        self.init { EmptyView() }
    }
}
