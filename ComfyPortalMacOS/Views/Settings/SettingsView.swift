//
//  SettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI

enum SettingsTab: String, Hashable {
    case general
    case privacySecurity

    var title: String {
        switch self {
        case .general: return "General"
        case .privacySecurity: return "Privacy"
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .privacySecurity: return "lock.shield"
        }
    }

}

struct SettingsView: View {

    static let selectedTabDefaultsKey = "settings.selectedTab"

    @AppStorage(Self.selectedTabDefaultsKey) private var selectionRawValue: String = SettingsTab.general.rawValue

    private var selection: Binding<SettingsTab> {
        Binding(
            get: { SettingsTab(rawValue: selectionRawValue) ?? .general },
            set: { selectionRawValue = $0.rawValue }
        )
    }

    var body: some View {
        SwiftUI.TabView(selection: selection) {
            GeneralSettingsView()
                .tabItem { Label(SettingsTab.general.title, systemImage: SettingsTab.general.symbol) }
                .tag(SettingsTab.general)

            PrivacySecuritySettingsView()
                .tabItem {
                    Label(SettingsTab.privacySecurity.title, systemImage: SettingsTab.privacySecurity.symbol)
                }
                .tag(SettingsTab.privacySecurity)
        }
        .tabViewStyle(.automatic)
        .frame(width: 860, height: 600)
        .padding(0)
        .controlSize(.regular)
    }
}
