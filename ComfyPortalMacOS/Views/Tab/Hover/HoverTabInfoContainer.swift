//
//  HoverTabInfoContainer.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/18/26.
//

import AppKit
import SwiftUI

struct HoverTabInfoContainer: View {

    let hoverTabInfo: HoverTabInfo?
    @State private var coordinateView = OverlayCoordinateView()

    var body: some View {
        GeometryReader { geometry in
            if let hoverTabInfo, let windowPoint = hoverTabInfo.point,
               coordinateView.window != nil {
                let point = coordinateView.convert(windowPoint, from: nil)
                let width = min(260, max(0, geometry.size.width - 24))
                HoverTabInfoView(info: hoverTabInfo)
                    .id(hoverTabInfo.tab.id)
                    .frame(width: width)
                    .offset(
                        x: max(12, min(point.x - width / 2, geometry.size.width - width - 12)),
                        y: point.y + 8
                    )
            }
        }
        .background(OverlayCoordinateReader(view: coordinateView))
        .allowsHitTesting(false)
    }
}

/// Matches the SwiftUI overlay's top-left origin for window-to-local conversion.
private final class OverlayCoordinateView: NSView {
    override var isFlipped: Bool { true }
}

private struct OverlayCoordinateReader: NSViewRepresentable {
    let view: OverlayCoordinateView

    func makeNSView(context: Context) -> OverlayCoordinateView {
        view
    }

    func updateNSView(_ nsView: OverlayCoordinateView, context: Context) {}
}
