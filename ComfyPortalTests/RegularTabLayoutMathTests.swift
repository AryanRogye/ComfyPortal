import Testing
@testable import ComfyPortal

@MainActor
struct RegularTabLayoutMathTests {
    @Test
    func selectedTabShrinksAfterInactiveTabsReachCompactWidth() {
        #expect(RegularTabLayoutMath.tabWidths(
            availableWidth: 250, tabCount: 3, activeIndex: 1
        ) == [40, 170, 40])
        #expect(RegularTabLayoutMath.tabWidths(
            availableWidth: 180, tabCount: 3, activeIndex: 1
        ) == [27, 126, 27])
        #expect(RegularTabLayoutMath.tabWidths(
            availableWidth: 60, tabCount: 3, activeIndex: 1
        ) == [20, 20, 20])
    }

    @Test
    func singleSelectedTabFitsAvailableWidth() {
        #expect(RegularTabLayoutMath.tabWidths(
            availableWidth: 100, tabCount: 1, activeIndex: 0
        ) == [100])
    }
}
