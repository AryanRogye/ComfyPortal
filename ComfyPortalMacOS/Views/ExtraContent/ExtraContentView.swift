//
//  ExtraContentView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/22/26.
//

import SwiftUI

struct ExtraContentView: View {

    let target: WebViewModel
    let height: CGFloat
    @Binding var extraFeaturesButton: CGPoint
    let onClickOption: (PanelOptions) async -> Void

    @State private var isShowingExtensions = false
    @State private var showExtraBrowserFeatures = false

    var body: some View {
        SearchViewButton("puzzlepiece.extension", color: target.iconColor, size: height) {
            isShowingExtensions.toggle()
        }
        .popover(isPresented: $isShowingExtensions, arrowEdge: .bottom) {
            AllExtensionsPopover(target: target, height: height)
        }

        SearchViewButton("ellipsis", color: target.iconColor, size: height, rotation: 90) {
            showExtraBrowserFeatures.toggle()
        }
        .background {
            GeometryReader { geometry in
                Color.clear
                    .preference(
                        key: ExtraFeaturesButtonPreferenceKey.self,
                        value: geometry.frame(in: .global)
                    )
            }
        }
        .onPreferenceChange(ExtraFeaturesButtonPreferenceKey.self) { frame in
            self.extraFeaturesButton = frame.origin
        }
        .popover(isPresented: $showExtraBrowserFeatures, arrowEdge: .bottom) {
            ExtraBrowserFeaturesPopover(onClickOption: onClickOption)
        }
    }
}


private struct ExtraFeaturesButtonPreferenceKey: PreferenceKey {
    static var defaultValue: CGRect = .zero

    static func reduce(
        value: inout CGRect,
        nextValue: () -> CGRect
    ) {
        value = nextValue()
    }
}
