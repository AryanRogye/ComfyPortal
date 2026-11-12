//
//  Tab.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import Foundation

protocol Tab: Identifiable where ID == UUID {
    var webViewModel: WebViewModel { get set }
}
extension Tab {
    public var id: UUID { webViewModel.id }
    var isPrivate: Bool { webViewModel.isPrivate }
}
