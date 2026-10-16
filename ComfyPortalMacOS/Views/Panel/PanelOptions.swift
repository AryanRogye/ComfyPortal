//
//  PanelOptions.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

enum PanelOptions: String, CaseIterable {
    case notes = "Notes"

    var symbol: String {
        switch self {
        case .notes:
            "note.text"
        }
    }
}
