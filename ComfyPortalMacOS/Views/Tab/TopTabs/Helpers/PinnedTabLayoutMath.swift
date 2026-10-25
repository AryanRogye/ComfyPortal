//
//  PinnedTabLayoutMath.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/25/26.
//


enum PinnedTabLayoutMath {
    public static let padding: CGFloat = 6
    static let verticalInset: CGFloat = 8
    static let extraTopInset: CGFloat = 2
    static let width: CGFloat = 30

    public static func tabWidths(
        tabCount: Int,
    ) -> [CGFloat] {
        guard tabCount > 0 else { return [] }
        return Array(repeating: width + padding, count: tabCount)
    }

    public static func determineWidthForPinnedTabs(
        withCount count: Int
    ) -> CGFloat {
        /// add padding to the left and right
        return CGFloat(count) * (width + padding)
    }
}
