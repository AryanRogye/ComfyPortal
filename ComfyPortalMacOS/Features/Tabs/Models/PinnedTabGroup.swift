//
//  PinnedTabGroup.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/2/26.
//

import SwiftUI

/// A named, collapsible set of pinned tabs. Lives in `TabManager.pinnedTabGroups`
/// next to `pinnedTabs`, so the plain pinned tabs are untouched by groups.
///
/// ```
///  [ pinned ][ (AI) (Dev) tab tab (Work) ][ regular ... ]
///                     ^ Dev is expanded
/// ```
struct PinnedTabGroup: Identifiable {
    let id: UUID
    var name: String
    var color: PinnedTabGroupColor
    var isExpanded: Bool
    var tabs: [PinnedTab]

    init(
        id: UUID = UUID(),
        name: String,
        color: PinnedTabGroupColor,
        isExpanded: Bool = false,
        tabs: [PinnedTab]
    ) {
        self.id = id
        self.name = name
        self.color = color
        self.isExpanded = isExpanded
        self.tabs = tabs
    }
}

enum PinnedTabGroupColor: String, Codable, CaseIterable {
    case purple
    case blue
    case green
    case orange
    case pink
    case red
    case yellow
    case gray

    var color: Color {
        switch self {
        case .purple: return Color(red: 0.69, green: 0.64, blue: 0.90)
        case .blue: return Color(red: 0.55, green: 0.72, blue: 0.92)
        case .green: return Color(red: 0.52, green: 0.82, blue: 0.70)
        case .orange: return Color(red: 0.96, green: 0.72, blue: 0.48)
        case .pink: return Color(red: 0.95, green: 0.62, blue: 0.78)
        case .red: return Color(red: 0.93, green: 0.52, blue: 0.50)
        case .yellow: return Color(red: 0.95, green: 0.84, blue: 0.45)
        case .gray: return Color(red: 0.70, green: 0.72, blue: 0.75)
        }
    }

    var displayName: String {
        rawValue.capitalized
    }

    /// Color a new group gets, so consecutive groups don't share one.
    ///
    /// Example: with 2 existing groups the next one is `.green`.
    static func colorForNewGroup(existingGroupCount: Int) -> PinnedTabGroupColor {
        allCases[existingGroupCount % allCases.count]
    }
}

/// Where a tab lives in `TabManager`
enum TabLocation: Hashable {
    case pinned
    case pinnedGroup(UUID)
    case regular
}
