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
    case passwords

    var title: String {
        switch self {
        case .general: return "General"
        case .privacySecurity: return "Privacy"
        case .passwords: return "Passwords"
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .privacySecurity: return "lock.shield"
        case .passwords: return "key"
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

            PasswordSettings()
                .tabItem {
                    Label(SettingsTab.passwords.title, systemImage: SettingsTab.passwords.symbol)
                }
                .tag(SettingsTab.passwords)
        }
        .tabViewStyle(.automatic)
        .frame(width: 860, height: 600)
        .padding(0)
        .controlSize(.regular)
    }
}
