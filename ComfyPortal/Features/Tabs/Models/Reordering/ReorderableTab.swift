//
//  ReorderableTab.swift
//  ComfyPortal
//

import Foundation
import CoreTransferable

enum ReorderableTab: Identifiable, Transferable {
    case pinned(PinnedTab)
    case regular(RegularTab)
    case reference(UUID)

    var id: UUID {
        switch self {
        case .pinned(let tab):
            tab.id
        case .regular(let tab):
            tab.id
        case .reference(let id):
            id
        }
    }

    var webViewModel: WebViewModel {
        switch self {
        case .pinned(let tab):
            tab.webViewModel
        case .regular(let tab):
            tab.webViewModel
        case .reference:
            preconditionFailure("Transferred tab references do not contain a web view")
        }
    }

    var pinnedTab: PinnedTab? {
        switch self {
        case .pinned(let tab):
            return tab
        case .regular(let tab):
            guard !tab.isPrivate else { return nil }
            return PinnedTab(vm: tab.webViewModel)
        case .reference:
            return nil
        }
    }

    var regularTab: RegularTab {
        switch self {
        case .pinned(let tab):
            RegularTab(vm: tab.webViewModel)
        case .regular(let tab):
            tab
        case .reference:
            preconditionFailure("Transferred tab references cannot become regular tabs directly")
        }
    }

    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(
            exporting: { $0.id.uuidString },
            importing: { value in
                guard let id = UUID(uuidString: value) else {
                    throw CocoaError(.coderInvalidValue)
                }
                return .reference(id)
            }
        )
    }
}
