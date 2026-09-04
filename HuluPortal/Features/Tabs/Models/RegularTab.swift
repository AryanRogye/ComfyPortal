//
//  RegularTab.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

struct RegularTab: Tab {
    var webViewModel: WebViewModel

    init(vm: WebViewModel) {
        self.webViewModel = vm
    }
}
