//
//  RegularTab.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import Foundation

struct RegularTab: Tab {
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
