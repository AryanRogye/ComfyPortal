//
//  TabExpirationTime.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/11/26.
//

import Defaults

public enum TabExpirationTime: String, CaseIterable, Defaults.Serializable {
    case never = "Never"
    case oneDay = "One Day"
    case twelveHours = "12 Hours"
    case sixHours = "6 Hours"
    case threeHours = "3 Hours"
    case oneHour = "1 Hour"

    private nonisolated static let oneSecondRaw: CGFloat = 60
    private nonisolated static let oneHourRaw: CGFloat = 60

    nonisolated var seconds: CGFloat {
        switch self {
        case .never:
            0
        case .oneDay:
            Self.oneSecondRaw * Self.oneHourRaw * 24
        case .twelveHours:
            Self.oneSecondRaw * Self.oneHourRaw * 12
        case .sixHours:
            Self.oneSecondRaw * Self.oneHourRaw * 6
        case .threeHours:
            Self.oneSecondRaw * Self.oneHourRaw * 3
        case .oneHour:
            Self.oneSecondRaw * Self.oneHourRaw * 1
        }
    }
}
