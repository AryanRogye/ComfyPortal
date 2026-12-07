import Testing
@testable import ComfyPortal

@MainActor
struct SearchSuggestionCollectionViewTests {
    @Test
    func shortSuggestionListsIncludeRowSpacingAndBottomInset() {
        #expect(SearchSuggestionCollectionView.documentHeight(for: 1) == 56)
        #expect(SearchSuggestionCollectionView.documentHeight(for: 2) == 104)
    }
}
