//
//  RegularTab.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import Foundation

public struct RegularTab: Tab {
    var webViewModel: WebViewModel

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
