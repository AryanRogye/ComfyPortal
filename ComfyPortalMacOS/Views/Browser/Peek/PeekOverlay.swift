//
//  PeekOverlay.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/11/26.
//

import SwiftUI

struct PeekOverlay: View {

    let shiftClickedUrl: URL
    let shiftClickedRect: CGRect
    let onClose: () -> Void

    init(shiftClickedUrl: URL, shiftClickedRect: CGRect, onClose: @escaping () -> Void) {
        self.shiftClickedUrl = shiftClickedUrl
        self.shiftClickedRect = shiftClickedRect
        self.onClose = onClose

        _xOffset = .init(initialValue: shiftClickedRect.minX)
        _yOffset = .init(initialValue: shiftClickedRect.minY)
        _width   = .init(initialValue: shiftClickedRect.width)
        _height  = .init(initialValue: shiftClickedRect.height)
    }

    @State private var xOffset: CGFloat
    @State private var yOffset: CGFloat
    @State private var width: CGFloat
    @State private var height: CGFloat

    /// Start Offset X and Y
    private var startXOffset: CGFloat {
        shiftClickedRect.minX
    }
    private var startYOffset: CGFloat {
        shiftClickedRect.minY
    }

    /// Start Width and Height
    private var startWidth: CGFloat {
        shiftClickedRect.width
    }
    private var startHeight: CGFloat {
        shiftClickedRect.height
    }

    /// End Offset X and Y
    private var endXOffset: CGFloat {
        leftInset
    }
    private var endYOffset: CGFloat {
        topInset
    }

    private let leftInset: CGFloat   = 50
    private let rightInset: CGFloat  = 50
    private let topInset: CGFloat    = 30
    private let bottomInset: CGFloat = 30

    var body: some View {
        GeometryReader { geo in

            let endWidth = geo.size.width - (leftInset + rightInset)
            let endHeight = geo.size.height - (topInset + bottomInset)

            RoundedRectangle(cornerRadius: 8)
                .stroke(.blue, lineWidth: 2)
                .background(.blue.opacity(0.1))
                .frame(width: width, height: height)
                .offset(x: xOffset, y: yOffset)
                .onTapGesture {
                    onClose()
                }
            /// ZStack centers children by default; pin to top-left so the
            /// offset is measured from the same (0, 0) as the rect.
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .task {
                    try? await Task.sleep(for: .seconds(0.1))
                    withAnimation(.spring) {
                        xOffset = endXOffset
                        yOffset = endYOffset
                        width = endWidth
                        height = endHeight
                    }
                }
        }
    }
}
