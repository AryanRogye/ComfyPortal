//
//  SearchTab.swift
//  SearchAutoComplete
//
//  Created by Aryan Rogye on 12/14/26.
//

import Foundation

public struct SearchTab {
    let id: UUID
    let title: String?
    let urlHost: String?
    let url: URL?

    public init(id: UUID, title: String?, urlHost: String?, url: URL?) {
        self.id = id
        self.title = title
        self.urlHost = urlHost
        self.url = url
    }
}
