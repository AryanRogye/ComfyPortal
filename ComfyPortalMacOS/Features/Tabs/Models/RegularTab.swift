//
//  RegularTab.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import Foundation
import WebKit

public struct RegularTab: Tab {
    var webViewModel: WebViewModel
    var split: SplitTabState?

    init(vm: WebViewModel) {
        self.webViewModel = vm
    }

    var isSplitFocused: Bool {
        guard let split else { return false }
        return split.webViewModel.isWebViewFocused || split.webViewModel.isSearchFocused
    }

    public func enterPictureInPicture() {
        if isSplitFocused {
            split?.webViewModel.enterPictureInPicture()
        } else {
            webViewModel.enterPictureInPicture()
        }
    }

    public func activateFindOnPage() {
        if isSplitFocused {
            split?.webViewModel.activateFindOnPage()
        } else {
            webViewModel.activateFindOnPage()
        }
    }

    public func reloadTab() {
        if isSplitFocused {
            split?.webViewModel.reload()
        } else {
            webViewModel.reload()
        }
    }

    public func resetZoom() {
        if isSplitFocused {
            split?.webViewModel.webView?.pageZoom = 1
        } else {
            webViewModel.webView?.pageZoom = 1
        }
    }

    public func zoomFocusedTabIn(by amount: CGFloat) {
        if isSplitFocused {
            split?.webViewModel.webView?.pageZoom += amount
        } else {
            webViewModel.webView?.pageZoom += amount
        }
    }

    public func zoomFocusedTabOut(by amount: CGFloat) {
        if isSplitFocused {
            guard let webView = split?.webViewModel.webView else { return }
            webView.pageZoom = max(0.25, webView.pageZoom - amount)
        } else {
            guard let webView = webViewModel.webView else { return }
            webView.pageZoom = max(0.25, webView.pageZoom - amount)
        }
    }

    public func toggleWebInspector() {
        if isSplitFocused {
            split?.webViewModel.toggleWebInspector()
        } else {
            webViewModel.toggleWebInspector()
        }
    }

    public func duplicate() -> RegularTab {
        let duplicate = RegularTab(
            vm: WebViewModel(
                pageTitle: self.webViewModel.pageTitle,
                isPrivate: self.webViewModel.isPrivate,
                services: self.webViewModel.services,
                websiteDataStore: self.webViewModel.dataStoreCreatedWith
            )
        )

        if let url = webViewModel.currentURL {
            duplicate.webViewModel.loadURL(url.absoluteString)
        }

        return duplicate
    }
}

@Observable
@MainActor
final class SplitTabState {
    var webViewModel: WebViewModel
    var dividerFraction: CGFloat = 0.5

    init(webViewModel: WebViewModel) {
        self.webViewModel = webViewModel
    }
}

extension [RegularTab] {
    mutating func removeAndGetPinned(at index: Int) -> PinnedTab? {

        guard self.indices.contains(index) else {
            return nil
        }
        let vm: WebViewModel = self[index].webViewModel
        let pinned: PinnedTab? = .init(vm: vm)

        /// Only remove if we have a pinned
        if pinned != nil {
            self.remove(at: index)
        }
        return pinned
    }
}
