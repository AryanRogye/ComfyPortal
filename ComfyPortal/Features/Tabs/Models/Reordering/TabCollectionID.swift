//
//  TabCollectionID.swift
//  ComfyPortal
//

import Foundation

nonisolated enum TabCollectionID: Hashable, Sendable {
    case regular
    case pinned
    case group(TabGroup.ID)
}
