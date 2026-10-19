//
//  HoverTabInfoContainer.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/18/26.
//

import SwiftUI

struct HoverTabInfoContainer: View {

    let hoverTabInfo: HoverTabInfo?

    var body: some View {
        GeometryReader { geometry in
            if let hoverTabInfo, let point = hoverTabInfo.point {
                let width = min(260, max(0, geometry.size.width - 24))
                HoverTabInfoView(info: hoverTabInfo)
                    .id(hoverTabInfo.tab.id)
                    .frame(width: width)
                    .offset(
                        x: max(12, min(point.x - width / 2, geometry.size.width - width - 12)),
                        y: max(62, point.y + 12)
                    )
            }
        }
        .allowsHitTesting(false)
    }
}
