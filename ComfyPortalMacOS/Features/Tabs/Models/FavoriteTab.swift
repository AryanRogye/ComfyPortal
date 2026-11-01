//
//  FavoriteTab.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/25/26.
//

import Foundation

struct FavoriteFolder {
    let id: UUID
    var name: String
    var items: [FavoriteItem]
}

enum FavoriteItem {
    case tab(PinnedTab)
    case folder(FavoriteFolder)

    var id: UUID {
        switch self {
        case .tab(let pinnedTab):
            pinnedTab.id
        case .folder(let favoriteFolder):
            favoriteFolder.id
        }
    }
}
