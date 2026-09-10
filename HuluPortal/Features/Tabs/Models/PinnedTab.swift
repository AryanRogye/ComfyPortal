//
//  PinnedTab.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import Foundation
import WebKit

struct PinnedTab: Tab {
    var initialUrl: URL
    var initialPageTitle: String
    var webViewModel: WebViewModel

    init?(vm: WebViewModel) {
        guard let initialUrl = vm.webView.url else { return nil }
        self.initialUrl = initialUrl
        self.initialPageTitle = vm.pageTitle
        self.webViewModel = vm
    }

    private init(
        vm: WebViewModel,
        initialUrl: URL,
        initialPageTitle: String
    ) {
        self.initialUrl = initialUrl
        self.initialPageTitle = initialPageTitle
        self.webViewModel = vm
    }

    public func duplicateInPlace() -> PinnedTab? {
        guard let url = webViewModel.currentURL else { return nil }

        let vm = WebViewModel(
            pageTitle: webViewModel.pageTitle,
            isPrivate: webViewModel.isPrivate,
            networkFilteringService: webViewModel.networkFilteringService,
            popupFilteringService: webViewModel.popupFilteringService
        )

        vm.loadURL(url.absoluteString)

        return PinnedTab(
            vm: vm,
            initialUrl: url,
            initialPageTitle: webViewModel.pageTitle
        )
    }

    public func duplicate() -> PinnedTab {

        let vm = WebViewModel(
            pageTitle: self.initialPageTitle,
            isPrivate: self.webViewModel.isPrivate,
            networkFilteringService: self.webViewModel.networkFilteringService,
            popupFilteringService: self.webViewModel.popupFilteringService
        )
        vm.loadURL(initialUrl.absoluteString)

        let duplicate = PinnedTab(
            vm: vm,
            initialUrl: initialUrl,
            initialPageTitle: initialPageTitle
        )

        return duplicate
    }
}

/// This is used for reordering
extension [PinnedTab] {
    func index(tabID: UUID) -> Int? {
        firstIndex(where: { $0.id == tabID })
    }
}
