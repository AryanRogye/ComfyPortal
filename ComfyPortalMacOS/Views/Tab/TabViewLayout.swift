//
//  TabViewLayout.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/14/26.
//

import SwiftUI

struct TabViewLayout: Layout {

    let width: CGFloat
    let height: CGFloat
    let activeIndex: Int

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ())
    -> CGSize {
        return .init(width: width, height: height)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {

        /// Height of the tab
        let tabHeight = bounds.height - 5

        /// half of the height
        let y = bounds.minY + (bounds.height - tabHeight) / 2

        /// MaxWidth we prefer if all can fit in there
        let maxWidth: CGFloat = 180

        /// Count of all the tabs
        let tabCount = subviews.count

        /// since we use maxWidth + 6 this would calculate the required width for tabs with
        /// 180 width would take
        let requiredWidth = CGFloat(tabCount) * maxWidth + CGFloat(tabCount) * 6

        /// if the 180 width tabs can all fit
        if requiredWidth <= bounds.width {

            var widthSoFar: CGFloat = bounds.minX

            for i in 0..<subviews.count {

                let subview = subviews[i]

                let currentWidth = maxWidth + 6
                let x = widthSoFar
                widthSoFar += currentWidth

                subview.place(
                    at: .init(
                        x: x,
                        y: y
                    ),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(
                        width: currentWidth,
                        height: tabHeight
                    ),
                )

            }
            return
        }

        /// this is a bit different, we need to calculate the best possible minWidth for a tab that can fit
        /// while letting an activeTab with 180 still able to be created
        let inactiveCount = CGFloat(max(tabCount - 1, 1))
        let availableForInactive = bounds.width - (maxWidth + 6)
        let fittingMinWidth = (availableForInactive / inactiveCount) - 6

        let minWidth: CGFloat = min(30, max(0, fittingMinWidth))

        /// for this we have to determine number of minWidth's before we can use all maxWidths
        var shrinkedCount: Int = 0
        var totalWidth = requiredWidth

        while totalWidth > bounds.width && shrinkedCount < tabCount {
            if shrinkedCount != activeIndex {
                totalWidth -= (maxWidth - minWidth)
            }
            shrinkedCount += 1
        }

        var widthSoFar: CGFloat = bounds.minX
        for i in 0..<shrinkedCount {
            let subview = subviews[i]

            let currentWidth = activeIndex == i ? maxWidth + 6 : minWidth + 6
            let x = widthSoFar
            widthSoFar += currentWidth

            subview.place(
                at: .init(
                    x: x,
                    y: y
                ),
                anchor: .topLeading,
                proposal: ProposedViewSize(
                    width: currentWidth,
                    height: tabHeight
                ),
            )
        }

        /// we need a width that can fit in this area
        let remainingTabs = CGFloat(tabCount - shrinkedCount)
        let remainingWidth = bounds.maxX - widthSoFar

        /// Check if the active tab falls in this remaining group
        let isActiveInRemaining = activeIndex >= shrinkedCount && activeIndex < tabCount

        /// Reserve space for the active tab so we only divide the true leftover space
        let flexibleTabsCount = isActiveInRemaining ? remainingTabs - 1 : remainingTabs
        let availableForFlexible = isActiveInRemaining ? remainingWidth - (maxWidth + 6) : remainingWidth

        let dynamicWidth = flexibleTabsCount > 0 ? (availableForFlexible / flexibleTabsCount) : (maxWidth + 6)
        let clampedRightWidth = min(max(dynamicWidth, minWidth + 6), maxWidth + 6)

        for i in shrinkedCount..<tabCount {

            let subview = subviews[i]

            let currentWidth = (i == activeIndex) ? (maxWidth + 6) : clampedRightWidth

            let x = widthSoFar
            widthSoFar += currentWidth

            subview.place(
                at: .init(
                    x: x,
                    y: y
                ),
                anchor: .topLeading,
                proposal: ProposedViewSize(
                    width: currentWidth,
                    height: tabHeight
                ),
            )
        }

        print("Total Shrinked Count We Need is: \(shrinkedCount)")
    }
}
