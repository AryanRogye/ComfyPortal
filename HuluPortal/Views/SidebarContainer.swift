//
//  SidebarContainer.swift
//  HuluPortal
//

import SwiftUI

struct SidebarContainer<Content: View, Sidebar: View>: View {

    @Binding private var showSidebar: Bool
    @State private var sidebarDragTranslation: CGFloat = 0
    @State private var isDraggingSidebar = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let content: Content
    private let sidebar: Sidebar
    private let sidebarWidth: CGFloat
    private let swipeCompletionThreshold: CGFloat = 0.4

    init(
        showSidebar: Binding<Bool>,
        sidebarWidth: CGFloat = 250,
        @ViewBuilder content: () -> Content,
        @ViewBuilder sidebar: () -> Sidebar
    ) {
        _showSidebar = showSidebar
        self.sidebarWidth = sidebarWidth
        self.content = content()
        self.sidebar = sidebar()
    }

    var body: some View {
        GeometryReader { geometry in
            let availableWidth = min(sidebarWidth, max(geometry.size.width, 1))
            let reveal = sidebarReveal(width: availableWidth)
            let progress = reveal / availableWidth

            ZStack(alignment: .leading) {
                content
                    .offset(x: reveal)

                Color.black
                    .opacity(0.5 * progress)
                    .ignoresSafeArea()
                    .allowsHitTesting(showSidebar)
                    .onTapGesture(perform: closeSidebar)

                sidebar
                    .offset(x: reveal - availableWidth)
            }
            .animation(sidebarAnimation, value: showSidebar)
            .simultaneousGesture(sidebarDragGesture(width: availableWidth))
        }
    }

    private func sidebarReveal(width: CGFloat) -> CGFloat {
        let restingPosition = showSidebar ? width : 0
        return min(max(restingPosition + sidebarDragTranslation, 0), width)
    }

    private func sidebarDragGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .onChanged { value in
                guard showSidebar else { return }

                if !isDraggingSidebar {
                    guard isHorizontalDrag(value) else { return }
                    isDraggingSidebar = true
                }

                sidebarDragTranslation = min(max(value.translation.width, -width), 0)
            }
            .onEnded { value in
                guard showSidebar, isDraggingSidebar else {
                    resetDragState()
                    return
                }

                let projectedReveal = width + value.predictedEndTranslation.width
                let shouldRemainOpen = projectedReveal > width * swipeCompletionThreshold

                withAnimation(sidebarAnimation) {
                    showSidebar = shouldRemainOpen
                    sidebarDragTranslation = 0
                    isDraggingSidebar = false
                }
            }
    }

    private func isHorizontalDrag(_ value: DragGesture.Value) -> Bool {
        abs(value.translation.width) > abs(value.translation.height)
    }

    private func closeSidebar() {
        withAnimation(sidebarAnimation) {
            showSidebar = false
            sidebarDragTranslation = 0
            isDraggingSidebar = false
        }
    }

    private func resetDragState() {
        sidebarDragTranslation = 0
        isDraggingSidebar = false
    }

    private var sidebarAnimation: Animation {
        if reduceMotion {
            .easeOut(duration: 0.15)
        } else {
            .interactiveSpring(response: 0.32, dampingFraction: 0.86)
        }
    }
}
