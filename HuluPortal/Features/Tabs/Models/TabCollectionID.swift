//
//  TabCollectionID.swift
//  HuluPortal
//

import Foundation

nonisolated enum TabCollectionID: Hashable, Sendable {
    case pinned
    case group(TabGroup.ID)
}
