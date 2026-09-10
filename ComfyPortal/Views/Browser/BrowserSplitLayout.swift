//
//  BrowserSplitLayout.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/7/26.
//

import SwiftUI

struct BrowserSplitLayout<Content: View>: View {

    /// to know if we're horizontal or vertical
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var usesHorizontalSplit: Bool {
        verticalSizeClass == .compact
    }

    @ViewBuilder var content: Content

    var body: some View {
        /// Collect Subviews and check split layout
        /// Split layouts should only be of size 1 or 2
        /// if size is 1, show that collection
        /// if size is 2, we need to decide if we're using a
        /// horizontal or vertical layout which is decided if the
        /// phone is in landscape or not
        Group(subviews: content) { collection in
            if collection.count == 2 {
                if usesHorizontalSplit {
                    HStack(spacing: 0) {
                        collection[0]

                        separator
                            .frame(maxHeight: .infinity)
                            .frame(width: 3)

                        collection[1]
                    }
                } else {
                    VStack(spacing: 0) {
                        collection[0]

                        separator
                            .frame(maxWidth: .infinity)
                            .frame(height: 3)

                        collection[1]
                    }
                }
            } else if collection.count == 1 {
                collection[0]
            } else {
#if DEBUG
                Text("Invalid Split Layout")
#else
                EmptyView()
#endif
            }
        }
    }

    private var separator: some View {
        Rectangle()
            .fill(Color(.separator))
    }
}
