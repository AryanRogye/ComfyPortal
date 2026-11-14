//
//  RegularTab.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import Foundation

public struct RegularTab: Tab {
    var webViewModel: WebViewModel
    var split: SplitTabState?

    init(vm: WebViewModel) {
        self.webViewModel = vm
    }

    public func duplicate() -> RegularTab {
        let duplicate = RegularTab(
            vm: WebViewModel(
                pageTitle: self.webViewModel.pageTitle,
                isPrivate: self.webViewModel.isPrivate,
                services: self.webViewModel.services
            )
        )

        if let url = webViewModel.currentURL {
            duplicate.webViewModel.loadURL(url.absoluteString)
        }

        return duplicate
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


/// Session-only second page and divider position owned by a regular tab.
@Observable
@MainActor
final class SplitTabState {
    var webViewModel: WebViewModel
    var dividerFraction: CGFloat = 0.5

    init(webViewModel: WebViewModel) {
        self.webViewModel = webViewModel
    }
}
