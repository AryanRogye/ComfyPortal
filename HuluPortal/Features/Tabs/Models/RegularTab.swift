//
//  RegularTab.swift
//  HuluPortal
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
                networkFilteringService: self.webViewModel.networkFilteringService,
                popupFilteringService: self.webViewModel.popupFilteringService
            )
        )

        if let url = webViewModel.currentURL {
            duplicate.webViewModel.loadURL(url.absoluteString)
        }

        return duplicate
    }
}
