//
//  SettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI

enum SettingsTab: String, Hashable, CaseIterable {
    case general = "General"
    case appearance = "Appearance"
    case privacySecurity = "Privacy"
    case connections = "Connections"
    case extensions = "Extensions"
    case passwords = "Passwords"
    case network = "Network"
    case updates = "Updates"

    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .appearance: return "paintbrush"
        case .privacySecurity: return "lock.shield"
        case .extensions: return "puzzlepiece.extension"
        case .passwords: return "key"
        case .connections: return "blocks"
        case .network: return "network"
        case .updates: return "arrow.2.circlepath"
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
        NavigationStack {
            SwiftUI.TabView(selection: selection) {
                GeneralSettingsView()
                    .tabItem { Label(SettingsTab.general.rawValue, systemImage: SettingsTab.general.symbol) }
                    .tag(SettingsTab.general)

                AppearanceSettings()
                    .tabItem { Label(SettingsTab.appearance.rawValue, systemImage: SettingsTab.appearance.symbol) }
                    .tag(SettingsTab.appearance)

                PrivacySecuritySettingsView()
                    .tabItem {
                        Label(SettingsTab.privacySecurity.rawValue, systemImage: SettingsTab.privacySecurity.symbol)
                    }
                    .tag(SettingsTab.privacySecurity)

                ConnectionSettings()
                    .tabItem {
                        Label(SettingsTab.connections.rawValue, image: SettingsTab.connections.symbol)
                    }
                    .tag(SettingsTab.connections)

                ExtensionSettingsView()
                    .tabItem {
                        Label(SettingsTab.extensions.rawValue, systemImage: SettingsTab.extensions.symbol)
                    }
                    .tag(SettingsTab.extensions)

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

                UpdateSettings()
                    .tabItem {
                        Label(SettingsTab.updates.rawValue, systemImage: SettingsTab.updates.symbol)
                    }
                    .tag(SettingsTab.updates)
            }
            .tabViewStyle(.automatic)
            .frame(width: 860, height: 600)
            .padding(0)
            .controlSize(.regular)
        }
    }
}
