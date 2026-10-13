//
//  SettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI

enum SettingsTab: String, Hashable {
    case general = "General"
    case privacySecurity = "Privacy"
    case passwords = "Passwords"
    case network = "Network"

    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .privacySecurity: return "lock.shield"
        case .passwords: return "key"
        case .network: return "network"
        }
    }

}

enum SettingsRouter {
    static func open(_ tab: SettingsTab) {
        UserDefaults.standard.set(tab.rawValue, forKey: SettingsView.selectedTabDefaultsKey)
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
                .tabItem { Label(SettingsTab.general.rawValue, systemImage: SettingsTab.general.symbol) }
                .tag(SettingsTab.general)

            PrivacySecuritySettingsView()
                .tabItem {
                    Label(SettingsTab.privacySecurity.rawValue, systemImage: SettingsTab.privacySecurity.symbol)
                }
                .tag(SettingsTab.privacySecurity)

            PasswordSettings()
                .tabItem {
                    Label(SettingsTab.passwords.rawValue, systemImage: SettingsTab.passwords.symbol)
                }
                .tag(SettingsTab.passwords)

            NetworkSettings()
                .tabItem {
                    Label(SettingsTab.network.rawValue, systemImage: SettingsTab.network.symbol)
                }
                .tag(SettingsTab.network)
        }
        .tabViewStyle(.automatic)
        .frame(width: 860, height: 600)
        .padding(0)
        .controlSize(.regular)
    }
}
