//
//  EmptyTabDropTarget.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/6/26.
//

import SwiftUI

struct EmptyTabDropTarget: View {
    let collectionID: TabCollectionID
    @Bindable var tabManager: TabManager

    var body: some View {
        Label("Drop tab here", systemImage: "arrow.down.to.line")
            .font(.footnote.weight(.medium))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(
                        .white.opacity(0.18),
                        style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                    )
            }
            .padding(.horizontal, 10)
            .contentShape(Rectangle())
            .dropDestination(for: ReorderableTab.self) { tabs, _ in
                tabManager.moveTabs(tabs, to: collectionID)
            }
    }
}
