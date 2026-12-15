//
//  SearchSuggestionScrollView.swift
//  ComfyBrowser
//
//  Created by Aryan Rogye on 5/16/26.
//

import AppKit

// MARK: - SearchSuggestionScrollView
/// Scroll container for omnibar suggestion rows.
///
/// This mirrors `SidebarScrollView`, wrapping the collection view so suggestion
/// lists stay fast even when the history-backed result set grows.
class SearchSuggestionScrollView: NSScrollView {
    
    let collectionView = SearchSuggestionCollectionView()
    private var itemCount: Int = 0
    
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }
    
    private func setup() {
        documentView = collectionView
        
        hasVerticalScroller = true
        hasHorizontalScroller = false
        
        drawsBackground = false
        backgroundColor = .clear
        
        autohidesScrollers = true
    }
    
    override func layout() {
        super.layout()
        resizeDocumentView()
    }
    
    /// Reloads rows and resizes the document view to contain every item.
    ///
    /// Example:
    ///     If suggestions grow from one row to five rows, the collection view's
    ///     document height grows too, so all five rows are inside the clickable
    ///     AppKit hit-test area.
    func reloadData(itemCount: Int) {
        self.itemCount = itemCount
        resizeDocumentView()
        collectionView.reloadData()
    }

    /// Keeps existing rows on screen as more providers return suggestions.
    func insertItems(at indexes: Set<IndexPath>, itemCount: Int) {
        self.itemCount = itemCount
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            collectionView.insertItems(at: indexes)
            resizeDocumentView()
        }
    }

    func scrollToItem(at index: Int) {
        guard (0..<itemCount).contains(index) else { return }
        layoutSubtreeIfNeeded()
        collectionView.layoutSubtreeIfNeeded()
        guard let itemFrame = collectionView.collectionViewLayout?
            .layoutAttributesForItem(at: IndexPath(item: index, section: 0))?.frame else { return }

        let visibleFrame = collectionView.visibleRect
        let padding: CGFloat = 6
        let targetY: CGFloat
        if itemFrame.minY < visibleFrame.minY + padding {
            targetY = itemFrame.minY - padding
        } else if itemFrame.maxY > visibleFrame.maxY - padding {
            targetY = itemFrame.maxY - visibleFrame.height + padding
        } else {
            return
        }

        contentView.scroll(to: NSPoint(x: 0, y: max(0, targetY)))
        reflectScrolledClipView(contentView)
    }
    
    private func resizeDocumentView() {
        let width = contentView.bounds.width
        let height = max(
            contentView.bounds.height,
            SearchSuggestionCollectionView.documentHeight(for: itemCount)
        )
        
        collectionView.frame = NSRect(
            x: 0,
            y: 0,
            width: width,
            height: height
        )
        collectionView.collectionViewLayout?.invalidateLayout()
    }
}
