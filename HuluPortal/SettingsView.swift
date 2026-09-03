//
//  SettingsView.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI
import WebKit

/// Settings sheet for tweaking portal behaviour.
struct SettingsView: View {

    @Bindable var tabManager: TabManager
    @Environment(\.dismiss) private var dismiss

    @AppStorage("desktopMode") private var desktopMode: Bool = true
    @AppStorage("customUserAgent") private var customUserAgent: String =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Safari/605.1.15"
    @AppStorage("autoRetryEnabled") private var autoRetryEnabled: Bool = true
    @AppStorage("retryDelay") private var retryDelay: Int = 5

    @State private var showClearCookiesConfirmation = false

    var body: some View {
        NavigationStack {
            Form {
                // MARK: – User Agent
                Section {
                    Toggle("Desktop Mode", isOn: $desktopMode)
                        .tint(.green)
                        .onChange(of: desktopMode) {
                            applyUAToAllTabs()
                        }

                    if desktopMode {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("User Agent")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextField("Custom UA", text: $customUserAgent, axis: .vertical)
                                .font(.system(size: 12, design: .monospaced))
                                .lineLimit(3...6)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .onSubmit { applyUAToAllTabs() }
                        }
                    }
                } header: {
                    Label("Browsing", systemImage: "desktopcomputer")
                }

                // MARK: – Retry
                Section {
                    Toggle("Auto-Retry on Error", isOn: $autoRetryEnabled)
                        .tint(.green)

                    if autoRetryEnabled {
                        Stepper(
                            "Retry Delay: \(retryDelay)s",
                            value: $retryDelay,
                            in: 1...30
                        )
                    }
                } header: {
                    Label("Reliability", systemImage: "arrow.triangle.2.circlepath")
                }

                // MARK: – Data
                Section {
                    Button(role: .destructive) {
                        showClearCookiesConfirmation = true
                    } label: {
                        Label("Clear All Cookies & Data", systemImage: "trash")
                    }
                } header: {
                    Label("Data", systemImage: "cylinder.split.1x2")
                }

                // MARK: – About
                Section {
                    HStack {
                        Text("Hulu Portal")
                            .font(.headline)
                        Spacer()
                        Text("v1.0")
                            .foregroundStyle(.secondary)
                    }
                    Text("A personal Hulu wrapper for a smoother iOS viewing experience.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Label("About", systemImage: "info.circle")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog(
                "Clear All Cookies & Site Data?",
                isPresented: $showClearCookiesConfirmation,
                titleVisibility: .visible
            ) {
                Button("Clear", role: .destructive) {
                    clearSiteData()
                }
            } message: {
                Text("You will be logged out of Hulu. This cannot be undone.")
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    // MARK: – Helpers

    private func applyUAToAllTabs() {
        for tab in tabManager.allTabs {
            tab.applyUserAgent()
            tab.reload()
        }
    }

    private func clearSiteData() {
        let dataStore = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        dataStore.fetchDataRecords(ofTypes: types) { records in
            dataStore.removeData(ofTypes: types, for: records) {
                Task { @MainActor in
                    for tab in tabManager.allTabs {
                        tab.loadHome()
                    }
                }
            }
        }
    }
}
