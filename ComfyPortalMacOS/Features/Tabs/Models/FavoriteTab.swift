//
//  FavoriteTab.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/25/26.
//

struct FavoriteFolder {
    let id: UUID
    var name: String
    var items: [FavoriteItem]
}

enum FavoriteItem {
    case tab(PinnedTab)
    case folder(FavoriteFolder)
}
