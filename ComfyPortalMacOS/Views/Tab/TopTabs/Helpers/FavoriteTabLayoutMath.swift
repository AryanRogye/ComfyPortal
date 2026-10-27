//
//  FavoriteTabLayoutMath.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/25/26.
//


enum FavoriteTabLayoutMath {

    static let maxWidth: CGFloat = 200

    static func idealWidth(count: Int) -> CGFloat {
        count == 0 ? maxWidth : min(maxWidth, CGFloat(count) * 36)
    }

    static func tabWidths(
        count: Int,
        availableWidth: CGFloat
    ) -> [CGFloat] {
        guard count > 1 else {
            return [maxWidth]
        }

        let width = min(
            maxWidth,
            availableWidth / CGFloat(count)
        )

        return Array(repeating: width, count: count)
    }
}
