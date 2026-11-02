//
//  GeneralSettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI
import UniformTypeIdentifiers
import Defaults

struct GeneralSettingsView: View {
    var body: some View {
        ScrollView {
            Form {
                VStack(alignment: .leading, spacing: 16) {

                    DefaultBrowserSettings()

                    /// Downloads Location
                    DownloadsLocation()

                    /// Panel Options
                    PanelOptionSettings()
                        .padding(.vertical, 12)

                    /// Search Engine
                    SearchEngineGeneralSettings()
                        .padding(.vertical, 12)

                    /// Desktop Mode
                    DesktopModeGeneralSettings()
                        .padding(.vertical, 12)

                    /// User Agent
                    UserAgentGeneralSettings()
                        .padding(.vertical, 12)

                    /// Retry Related
                    AutoRetryGeneralSettings()
                        .padding(.vertical, 12)

                    /// MCP Related
                    MCPGeneralSettings()
                        .padding(.vertical, 12)

                    /// Warn Before Quitting
                    WarnBeforeQuitting()
                        .padding(.vertical, 12)

                    /// App Logging
                    AppLoggingGeneralSettings()
                        .padding(.vertical, 12)
                }
                .padding(.horizontal)
                .padding(.top)
            }
        }
    }
}

private struct GeneralSettingsOption<Content: View>: View {

    let header: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(header)
                .font(.headline)

            content
        }
    }
}

private struct GeneralSettingsRow<Content: View>: View {

    let header: String
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: .center) {
            Text(header)
                .font(.headline)

            Spacer()

            content
        }
    }
}

private struct DefaultBrowserSettings: View {

    @State private var hasDeterminedDefaultBrowser: Bool = false
    @State private var isDefaultBrowser: Bool = false
    @State private var defaultBrowser: String? = nil

    var body: some View {
        HStack {
            if hasDeterminedDefaultBrowser, !isDefaultBrowser, let defaultBrowser {
                Text("ComfyPortal is not your default web browser.")
                Spacer()
                Text("Change From \(defaultBrowser)")
                Button("Set Default...") {
                    makeDefaultBrowser()
                }
            }
        }
        .onAppear {
            checkDefaultBrowser()
        }
    }

    func makeDefaultBrowser() {
        let bundleID = "com.aryanrogye.ComfyPortalMacOS"

        for scheme in ["http", "https"] {
            let status = LSSetDefaultHandlerForURLScheme(
                scheme as NSString,
                bundleID as NSString
            )

            if status != noErr {
                print("Failed to set \(scheme): \(status)")
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            checkDefaultBrowser()
        }
    }

    func checkDefaultBrowser() {
        let bundleIDs = [
            "com.aryanrogye.ComfyPortalMacOS",
            "com.aryanrogye.ComfyPortalMacOS.Debug"
        ]

        let http = LSCopyDefaultHandlerForURLScheme("http" as NSString)?
            .takeRetainedValue() as String?

        let https = LSCopyDefaultHandlerForURLScheme("https" as NSString)?
            .takeRetainedValue() as String?

        isDefaultBrowser =
        http.map { bundleIDs.contains($0) } == true &&
        https.map { bundleIDs.contains($0) } == true

        if let https {
            defaultBrowser = NSWorkspace.shared
                .urlForApplication(withBundleIdentifier: https)?
                .deletingPathExtension()
                .lastPathComponent ?? https
        }

        hasDeterminedDefaultBrowser = true
    }
}

private struct DownloadsLocation: View {

    @Environment(WebDownloadManager.self) var downloader
    @State private var pickLocation = false

    @State private var error: String?
    @State private var showError: Bool = false

    var body: some View {
        GeneralSettingsOption(header: "Downloads") {
            if let downloadLocation = downloader.downloadURL {
                HStack {
                    Image(systemName: "folder")
                        .font(.system(size: 22))
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(downloadLocation.lastPathComponent)
                            .font(.system(size: 13, weight: .medium))

                        Text(downloadLocation.path())
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(downloadLocation.path())
                    }

                    Spacer()

                    Button("Open") {
                        NSWorkspace.shared.open(downloadLocation)
                    }
                    Button("Change...") {
                        pickLocation = true
                    }

                }
            }
        }
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
        .fileImporter(
            isPresented: $pickLocation,
            allowedContentTypes: [.folder]) { result in
                switch result {
                case .success(let success):
                    downloader.storeURL(success)
                case .failure(let failure):
                    self.error = failure.localizedDescription
                    self.showError = true
                }
            }

    }
}

private struct PanelOptionSettings: View {

    @Default(.enableLLMProvider)
    private var enableLLMProvider

    @Default(.llmProvider)
    private var llmProvider

    var body: some View {
        GeneralSettingsOption(header: "Panel Options") {
            HStack {
                Text("Enable LLM Panel")
                    .font(.system(size: 13, weight: .medium))
                Spacer()

                Toggle("", isOn: $enableLLMProvider)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            if enableLLMProvider {
                Picker("LLM Provider", selection: $llmProvider) {
                    Text("None")
                        .tag(nil as LLMProviderModel?)

                    ForEach(LLMProviderModel.allCases, id: \.self) { provider in
                        Text(provider.rawValue)
                            .tag(provider as LLMProviderModel?)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .disabled(!enableLLMProvider)
            }
        }
    }
}

// MARK: - Search Engine
private struct SearchEngineGeneralSettings: View {

    @Default(.searchEngine)
    private var searchEngine

    var body: some View {
        GeneralSettingsOption(header: "Search Engine") {
            Picker("Search Engine:", selection: $searchEngine) {
                ForEach(SearchEngine.allCases, id: \.self) { engine in
                    Text(engine.rawValue).tag(engine)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .onChange(of: searchEngine) {
                postSearchEngineDidChange()
            }
        }
    }
    /// - Tag: settingsView_searchEngineDidChange_ns
    private func postSearchEngineDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.searchEngineDidChange,
            object: self
        )
    }
}

// MARK: - Desktop Mode
private struct DesktopModeGeneralSettings: View {

    @Default(.desktopMode)
    private var desktopMode

    var body: some View {
        GeneralSettingsRow(header: "Desktop Mode") {
            Toggle("Desktop Mode", isOn: $desktopMode)
                .labelsHidden()
                .toggleStyle(.switch)
                .onChange(of: desktopMode) {
                    postDesktopModeDidChange()
                }
        }
    }

    /// - Tag: settingsView_desktopModeDidChange_ns
    private func postDesktopModeDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.desktopModeDidChange,
            object: self
        )
    }
}

// MARK: - User Agent
private struct UserAgentGeneralSettings: View {

    @Default(.desktopMode)
    private var desktopMode

    @Default(.customUserAgent)
    private var customUserAgent

    var body: some View {
        if desktopMode {
            GeneralSettingsOption(header: "Custom User Agent") {
                TextField(
                    "",
                    text: $customUserAgent,
                    axis: .vertical
                )
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12, design: .monospaced))
                .lineLimit(2...4)
                .autocorrectionDisabled()
                .onSubmit {
                    postCustomUserAgentDidChange()
                }
            }
        }
    }

    private func postCustomUserAgentDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.customUserAgentDidChange,
            object: self
        )
    }
}

// MARK: - Auto Retry
private struct AutoRetryGeneralSettings: View {

    @Default(.autoRetryEnabled)
    private var autoRetryEnabled

    var body: some View {
        GeneralSettingsRow(header: "Auto-Retry on Error") {
            Toggle("Auto-Retry on Error", isOn: $autoRetryEnabled)
                .labelsHidden()
                .toggleStyle(.switch)
                .onChange(of: autoRetryEnabled) {
                    postAutoRetryEnabledDidChange()
                }

        }
    }

    /// - Tag: settingsView_autoRetryEnabledDidChange_ns
    private func postAutoRetryEnabledDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.autoRetryEnabledDidChange,
            object: self
        )
    }
}

private struct MCPGeneralSettings: View {
    @Environment(MCPManager.self) var mcpManager

    @State private var editedIP = ""
    @State private var editedPort = ""
    @State private var validationError: String?

    private var hasChanges: Bool {
        editedIP != mcpManager.mcpIP ||
        editedPort != String(mcpManager.mcpPort)
    }

    var body: some View {
        @Bindable var mcpManager = mcpManager

        GeneralSettingsOption(header: "MCP") {
            GeneralSettingsRow(header: "Enable MCP Server") {
                Toggle("Enable MCP Server", isOn: $mcpManager.isEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }

            VStack(alignment: .leading, spacing: 12) {
                TextField(
                    "Host:",
                    text: $editedIP,
                    prompt: Text("127.0.0.1")
                )
                .textFieldStyle(.roundedBorder)

                TextField(
                    "Port:",
                    text: $editedPort,
                    prompt: Text("1080")
                )
                .textFieldStyle(.roundedBorder)

                if let error = validationError ?? mcpManager.error {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                HStack {
                    Spacer()

                    Button("Save") {
                        saveSettings()
                    }
                    .disabled(!hasChanges)
                }
            }
        }
        .onAppear {
            editedIP = mcpManager.mcpIP
            editedPort = String(mcpManager.mcpPort)
        }
    }

    private func saveSettings() {
        guard let port = Int(editedPort),
              (1024...65535).contains(port) else {
            validationError = "Port must be between 1024 and 65535."
            return
        }

        guard !editedIP.trimmingCharacters(in: .whitespaces).isEmpty else {
            validationError = "Host cannot be empty."
            return
        }

        validationError = nil

        mcpManager.mcpIP = editedIP
        mcpManager.mcpPort = port
    }
}

private struct WarnBeforeQuitting: View {

    @Environment(DefaultsManager.self) var defaultsManager

    var body: some View {

        @Bindable var defaultsManager = defaultsManager

        GeneralSettingsRow(header: "Warn Before Quitting") {
            Toggle("Warn Before Quitting", isOn: $defaultsManager.warnBeforeQuitting)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }
}

private struct AppLoggingGeneralSettings: View {
    @Default(.enableAppLogging) private var enableAppLogging


    var body: some View {
        GeneralSettingsRow(header: "Enable App Logging") {
            Toggle("Enable App Logging", isOn: $enableAppLogging)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }
}

// MARK: - Retry Delay
private struct RetryDelayGeneralSettings: View {

    @Default(.retryDelay)
    private var retryDelay

    @Default(.autoRetryEnabled)
    private var autoRetryEnabled

    var body: some View {
        HStack {
            Spacer()
            if autoRetryEnabled {
                Stepper(
                    "Retry Delay: \(retryDelay)s",
                    value: $retryDelay,
                    in: 1...30
                )
            }
            Spacer()
        }
        .onChange(of: retryDelay) {
            postRetryDelayDidChange()
        }

    }

    /// - Tag: settingsView_retryDelayDidChange_ns
    private func postRetryDelayDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.retryDelayDidChange,
            object: self
        )
    }
}


#Preview {
    @Previewable @State var webDownloads = WebDownloadManager()
    @Previewable @State var defaultsManager = DefaultsManager()

    GeneralSettingsView()
        .environment(webDownloads)
        .environment(defaultsManager)
}
