//
//  TabBarSizing.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/28/26.
//

import SwiftUI

@Observable
@MainActor
final class TabBarSizing {
    var height: CGFloat = 70
    var startingHeight: CGFloat = 70
    let minHeight: CGFloat = 70
    var maxHeight: CGFloat? = nil
    let minRadius: CGFloat = 0
    let maxRadius: CGFloat = 32

    var showExpandedTabView: Bool = false

    var heightPhase: CGFloat {
        guard let maxHeight, maxHeight > minHeight else { return 0 }

        return min(max((height - minHeight) / (maxHeight - minHeight), 0), 1)
    }

    var cornerRadius: CGFloat {
        return minRadius + heightPhase * (maxRadius - minRadius);
    }

    var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius)
    }

    func expandTabView() {
        guard let maxHeight else { return }
        withAnimation(.snappy) {
            self.height = maxHeight
        }
        self.startingHeight = height
        triggerTabView()
    }

    func collapseTabView() {
        withAnimation(.snappy) {
            self.height = minHeight
        }
        self.startingHeight = height
        triggerTabView()
    }


    func triggerTabView() {
        let shouldShow = heightPhase >= 0.85

        guard showExpandedTabView != shouldShow else { return }

        withAnimation(.easeInOut(duration: 0.2)) {
            showExpandedTabView = shouldShow
        }
    }
}
