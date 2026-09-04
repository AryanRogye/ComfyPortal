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
}

/// This is used for reordering
extension [PinnedTab] {
    func index(tabID: UUID) -> Int? {
        firstIndex(where: { $0.id == tabID })
    }
}
