//
//  SettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI
import WebKit
import Defaults

/// Settings sheet for tweaking portal behaviour.
struct SettingsView: View {

    @Environment(PasskeyService.self) var passkeyService
    @Environment(DefaultsManager.self) var defaultsManager
    @Bindable var tabManager: TabManager
    @Environment(\.dismiss) private var dismiss

    @Default(.desktopMode)
    private var desktopMode

    @Default(.customUserAgent)
    private var customUserAgent

    @Default(.autoRetryEnabled)
    private var autoRetryEnabled

    @Default(.retryDelay)
    private var retryDelay

    @Default(.searchEngine)
    private var searchEngine

    @State private var showClearCookiesConfirmation = false
    @State private var isClearingSiteData = false
    @State private var siteDataError: String?
    @State private var showSiteDataError = false

    var body: some View {
        NavigationStack {
            Form {
                #if DEBUG
                DebugSettingsView(defaultsManager: defaultsManager)
                #endif

                Picker("Search Engine", selection: $searchEngine) {
                    ForEach(SearchEngine.allCases, id: \.self) { engine in
                        Text(engine.rawValue).tag(engine)
                    }
                }

                PasskeySettingsSection(passkeyService: passkeyService)
                // MARK: – User Agent
                Section {
                    Toggle("Desktop Mode", isOn: $desktopMode)
                        .tint(.green)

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
                                .onSubmit { postCustomUserAgentDidChange() }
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
                    .disabled(isClearingSiteData)
                } header: {
                    Label("Data", systemImage: "cylinder.split.1x2")
                }

                // MARK: – About
                Section {
                    HStack {
                        Text("Comfy Portal")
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
                Text("You will be logged out of websites, including Outlook. This cannot be undone.")
            }
            .alert("Couldn’t Clear Website Data", isPresented: $showSiteDataError) {
                Button("OK", role: .cancel) { siteDataError = nil }
            } message: {
                Text(siteDataError ?? "Please try again.")
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onChange(of: desktopMode) {
            postDesktopModeDidChange()
        }
        .onChange(of: autoRetryEnabled) {
            postAutoRetryEnabledDidChange()
        }
        .onChange(of: retryDelay) {
            postRetryDelayDidChange()
        }
        .onChange(of: searchEngine) {
            postSearchEngineDidChange()
        }
    }

    /// - Tag: settingsView_desktopModeDidChange
    private func postDesktopModeDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.desktopModeDidChange,
            object: self
        )
    }

    /// - Tag: settingsView_customUserAgentDidChange
    private func postCustomUserAgentDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.customUserAgentDidChange,
            object: self
        )
    }

    /// - Tag: settingsView_autoRetryEnabledDidChange
    private func postAutoRetryEnabledDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.autoRetryEnabledDidChange,
            object: self
        )
    }

    /// - Tag: settingsView_retryDelayDidChange
    private func postRetryDelayDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.retryDelayDidChange,
            object: self
        )
    }

    /// - Tag: settingsView_searchEngineDidChange
    private func postSearchEngineDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.searchEngineDidChange,
            object: self
        )
    }

    // MARK: – Helpers
    private func clearSiteData() {
        guard !isClearingSiteData else { return }
        isClearingSiteData = true
        for tab in tabManager.allTabs { tab.stopLoading() }
        Task {
            defer { isClearingSiteData = false }
            do {
                try await MicrosoftSessionStore.shared.clearAllSiteData()
                for tab in tabManager.allTabs {
                    tab.loadHome()
                }
            } catch {
                siteDataError = "The saved sign-in could not be removed. Please try again."
                showSiteDataError = true
            }
        }
    }
}
