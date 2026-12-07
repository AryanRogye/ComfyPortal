//
//  TabHoverConfig.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/6/26.
//

import Defaults

enum TabHoverTime: String, CaseIterable, Codable, Defaults.Serializable {
    case never = "Never"
    case oneSecond = "One Second"
    case twoSeconds = "Two Seconds"
    case fiveSeconds = "Five Seconds"
    case tenSeconds = "Ten Seconds"

    var value: Double? {
        switch self {
        case .never:
            nil
        case .oneSecond:
            1
        case .twoSeconds:
            2
        case .fiveSeconds:
            5
        case .tenSeconds:
            10
        }
    }
}
