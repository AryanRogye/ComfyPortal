//
//  ExtensionSettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/24/26.
//

import SwiftUI
import WebKit
import UniformTypeIdentifiers

/// What the sidebar has selected.
///
/// Extensions are stored by `url` instead of the whole `SafariExtension`, because a reload
/// builds new `SafariExtension` values (with new `NSImage`s) and the selection would stop
/// matching its row.
private enum ExtensionSettingsSelection: Hashable {
    case addExtensions
    case installed(URL)
    case discovered(URL)
    case suggested(SuggestedExtension.ID)
}

/// An App Store app that ships a Safari Web Extension that works in ComfyPortal.
private struct SuggestedExtension: Identifiable, Hashable {
    var id: String { appStoreID }
    let name: String
    let developer: String
    let summary: String
    let symbolName: String
    let appStoreID: String
    /// The `appName` the extension gets once it is discovered or installed.
    /// Example: the App Store lists "Bitwarden Password Manager", but the app on disk is "Bitwarden".
    let matchingAppName: String

    var appStoreURL: URL {
        URL(string: "macappstore://itunes.apple.com/app/id\(appStoreID)")!
    }

    static let all: [SuggestedExtension] = [
        SuggestedExtension(
            name: "uBlock Origin Lite",
            developer: "Raymond Hill",
            summary: "A lightweight content blocker that blocks ads and trackers.",
            symbolName: "shield.lefthalf.filled",
            appStoreID: "6745342698",
            matchingAppName: "uBlock Origin Lite"
        ),
        SuggestedExtension(
            name: "Bitwarden Password Manager",
            developer: "Bitwarden Inc",
            summary: "Fill passwords, passkeys, and cards from your Bitwarden vault.",
            symbolName: "lock.shield",
            appStoreID: "1137397744",
            matchingAppName: "Bitwarden"
        ),
    ]
}

struct ExtensionSettingsView: View {

    @Environment(ProfileManager.self) private var profileManager
    @State private var findExtensionsInFolder: Bool = false
    @State private var isFindingExtensions: Bool = false
    @State private var isFindingInstalledExtensions: Bool = false

    @State private var error: String?
    @State private var showError: Bool = false

    @State private var installedExtensions: [SafariExtension] = []
    @State private var extensions: [SafariExtension] = []

    @State private var selection: ExtensionSettingsSelection? = .addExtensions

    @State private var lastUrlSearched: URL?

    /// Suggestions the user does not have yet.
    /// Hidden once the app is discovered on disk or its extension is installed,
    /// since it then shows up under Discovered or Your Extensions instead.
    private var suggestedExtensions: [SuggestedExtension] {
        SuggestedExtension.all.filter { suggestedExtension in
            !installedExtensions.contains { $0.appName == suggestedExtension.matchingAppName }
                && !extensions.contains { $0.appName == suggestedExtension.matchingAppName }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {

            VStack(alignment: .leading) {
                Text("Extensions For \(profileManager.selectedProfile.name) Profile")
                    .font(.title)
                    .fontWeight(.bold)

                Text("Note extensions are per profile. to install extensions on a specific profile, select the profile first and then come back to this screen.")
                    .font(.callout)
                    .fontWeight(.medium)
                    .foregroundStyle(.secondary.opacity(0.7))
            }

            HStack(spacing: 0) {
                sidebar
                    .frame(width: 220)

                Divider()

                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .clipShape(.rect(cornerRadius: 10))
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color(nsColor: .separatorColor))
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
        .fileImporter(
            isPresented: $findExtensionsInFolder,
            allowedContentTypes: [.folder]
        ) { result in
            switch result {
            case .success(let url):
                Task {
                    await findExtensionsInFolder(url)
                }
            case .failure(let error):
                self.error = error.localizedDescription
                self.showError = true
            }
        }
        .task {
            await getInstalledExtensions()
        }
        .onChange(of: suggestedExtensions) { _, newSuggestedExtensions in
            /// The selected suggestion was just discovered or installed and left the sidebar,
            /// so follow it to its new row instead of leaving nothing selected.
            guard case .suggested(let id) = selection,
                  !newSuggestedExtensions.contains(where: { $0.id == id }),
                  let suggestedExtension = SuggestedExtension.all.first(where: { $0.id == id }) else { return }

            if let installedExtension = installedExtensions.first(where: { $0.appName == suggestedExtension.matchingAppName }) {
                selection = .installed(installedExtension.url)
            } else if let discoveredExtension = extensions.first(where: { $0.appName == suggestedExtension.matchingAppName }) {
                selection = .discovered(discoveredExtension.url)
            } else {
                selection = .addExtensions
            }
        }
    }
}

// MARK: - Sidebar
extension ExtensionSettingsView {

    private var sidebar: some View {
        List(selection: $selection) {
            Label("Add Extensions", systemImage: "plus.circle")
                .tag(ExtensionSettingsSelection.addExtensions)

            Section {
                if installedExtensions.isEmpty && !isFindingInstalledExtensions {
                    Text("No extensions installed")
                        .foregroundStyle(.secondary)
                }

                ForEach(installedExtensions) { safariExtension in
                    extensionRow(safariExtension)
                        .tag(ExtensionSettingsSelection.installed(safariExtension.url))
                }
            } header: {
                HStack {
                    Text("Your Extensions")

                    Spacer()

                    if isFindingInstalledExtensions {
                        ProgressView()
                            .controlSize(.mini)
                    } else {
                        Button {
                            Task {
                                await getInstalledExtensions()
                            }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                        .help("Reload Extensions")
                        .padding(.trailing, 16)
                    }
                }
            }

            if !extensions.isEmpty || isFindingExtensions {
                Section {
                    ForEach(extensions) { safariExtension in
                        extensionRow(safariExtension)
                            .tag(ExtensionSettingsSelection.discovered(safariExtension.url))
                    }
                } header: {
                    sectionHeader("Discovered", isLoading: isFindingExtensions)
                }
            }

            if !suggestedExtensions.isEmpty {
                Section("Suggested") {
                    ForEach(suggestedExtensions) { suggestedExtension in
                        Label {
                            Text(suggestedExtension.name)
                                .lineLimit(1)
                        } icon: {
                            Image(systemName: suggestedExtension.symbolName)
                        }
                        .tag(ExtensionSettingsSelection.suggested(suggestedExtension.id))
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func sectionHeader(_ title: String, isLoading: Bool) -> some View {
        HStack {
            Text(title)
            Spacer()
            if isLoading {
                ProgressView()
                    .controlSize(.mini)
            }
        }
    }

    private func extensionRow(_ safariExtension: SafariExtension) -> some View {
        Label {
            Text(safariExtension.appName)
                .lineLimit(1)
        } icon: {
            Image(nsImage: safariExtension.image)
                .resizable()
                .scaledToFit()
                .frame(width: 18, height: 18)
        }
    }
}

// MARK: - Detail
extension ExtensionSettingsView {

    /// Picks the page for the sidebar selection.
    /// Falls back to the Add Extensions page when the selected extension no longer exists,
    /// for example right after it was uninstalled.
    @ViewBuilder
    private var detail: some View {
        switch selection {
        case .installed(let url):
            if let safariExtension = installedExtensions.first(where: { $0.url == url }) {
                extensionDetail(safariExtension, isInstalled: true)
            } else {
                addExtensionsPage
            }
        case .discovered(let url):
            if let safariExtension = extensions.first(where: { $0.url == url }) {
                extensionDetail(safariExtension, isInstalled: false)
            } else {
                addExtensionsPage
            }
        case .suggested(let id):
            if let suggestedExtension = suggestedExtensions.first(where: { $0.id == id }) {
                SuggestedExtensionDetailView(suggestedExtension: suggestedExtension)
            } else {
                addExtensionsPage
            }
        case .addExtensions, nil:
            addExtensionsPage
        }
    }

    private func extensionDetail(_ safariExtension: SafariExtension, isInstalled: Bool) -> some View {
        DetailedExtensionView(
            safariExtension: safariExtension,
            profile: profileManager.selectedProfile,
            isInstalled: isInstalled,
            didInstall: {
                Task {
                    await reloadAfterInstallOrUninstall(thenSelect: safariExtension.bundleIdentifier)
                }
            },
            didUninstall: {
                Task {
                    await reloadAfterInstallOrUninstall(thenSelect: nil)
                }
            }
        )
        /// New identity per extension so its loaded manifest and alerts do not carry over.
        .id(safariExtension.url)
    }

    private var addExtensionsPage: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    Image(systemName: "puzzlepiece.extension.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 64, height: 64)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Add Extensions")
                            .font(.title2.bold())
                        Text("ComfyPortal runs the Safari Web Extensions that come with apps on your Mac. Find them, then install the ones you want.")
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                LabeledContent {
                    Button("Scan") {
                        if let applicationsURL = FileManager.default.urls(
                            for: .applicationDirectory,
                            in: .localDomainMask
                        ).first {
                            Task {
                                await findExtensionsInFolder(applicationsURL)
                            }
                        }
                    }
                    .disabled(isFindingExtensions)
                } label: {
                    Text("Applications Folder")
                    Text("Look for extensions in every app you have installed.")
                }

                LabeledContent {
                    Button("Choose...") {
                        findExtensionsInFolder = true
                    }
                    .disabled(isFindingExtensions)
                } label: {
                    Text("Another Folder")
                    Text("Pick a folder that contains apps or .appex bundles.")
                }

                if isFindingExtensions {
                    HStack(spacing: 8) {
                        ProgressView()
                            .controlSize(.small)
                        Text("Searching \(lastUrlSearched?.lastPathComponent ?? "folder")...")
                            .foregroundStyle(.secondary)
                    }
                } else if let lastUrlSearched {
                    scanResult(in: lastUrlSearched)
                }
            } header: {
                Text("Find on This Mac")
            }

            if !suggestedExtensions.isEmpty {
                Section {
                    ForEach(suggestedExtensions) { suggestedExtension in
                        LabeledContent {
                            Button("Get") {
                                NSWorkspace.shared.open(suggestedExtension.appStoreURL)
                            }
                        } label: {
                            Label {
                                Text(suggestedExtension.name)
                                Text(suggestedExtension.summary)
                            } icon: {
                                Image(systemName: suggestedExtension.symbolName)
                            }
                        }
                    }
                } header: {
                    Text("Get from the App Store")
                } footer: {
                    Text("After the app finishes downloading, scan your Applications folder to add its extension.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
    }

    /// Example: "Found 2 new extensions in Applications." with a button per extension.
    @ViewBuilder
    private func scanResult(in url: URL) -> some View {
        if extensions.isEmpty {
            Label("No new extensions found in \(url.lastPathComponent).", systemImage: "magnifyingglass")
                .foregroundStyle(.secondary)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Label(
                    "Found \(extensions.count) new \(extensions.count == 1 ? "extension" : "extensions") in \(url.lastPathComponent).",
                    systemImage: "checkmark.circle.fill"
                )
                .foregroundStyle(.secondary)

                HStack {
                    ForEach(extensions) { safariExtension in
                        Button {
                            selection = .discovered(safariExtension.url)
                        } label: {
                            extensionRow(safariExtension)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Loading
extension ExtensionSettingsView {

    private func findExtensionsInFolder(_ url: URL) async {
        if isFindingExtensions { return }
        isFindingExtensions = true
        defer { isFindingExtensions = false }

        self.lastUrlSearched = url
        let profile = profileManager.selectedProfile
        let foundExtensions = await WebExtensionDiscovery.discover(
            in: url,
            installationDirectory: WebExtensionDiscovery.installationDirectory(for: profile.name)
        )
        withAnimation {
            extensions = foundExtensions
        }
    }

    private func getInstalledExtensions() async {

        if isFindingInstalledExtensions { return }

        isFindingInstalledExtensions = true
        defer { isFindingInstalledExtensions = false }

        let profile = profileManager.selectedProfile

        let foundInstalledExtensions = await WebExtensionDiscovery.installedExtensions(for: profile.name)
        withAnimation {
            installedExtensions = foundInstalledExtensions
        }
    }

    /// Refreshes both lists after an install or uninstall without flashing them empty.
    ///
    /// The installed list is a quick read of Application Support, so it goes first.
    /// The folder rescan can walk all of `/Applications`, so it goes last, and the old
    /// rows stay on screen until it finishes.
    ///
    /// Pass the `bundleIdentifier` that was just installed to select its new installed row,
    /// or nil to go back to the Add Extensions page.
    private func reloadAfterInstallOrUninstall(thenSelect bundleIdentifier: String?) async {
        await getInstalledExtensions()

        if let bundleIdentifier,
           let installedExtension = installedExtensions.first(where: { $0.bundleIdentifier == bundleIdentifier }) {
            selection = .installed(installedExtension.url)
        } else {
            selection = .addExtensions
        }

        /// Hide a just-installed extension from the discovered list right away instead of
        /// showing it twice until the rescan finishes.
        withAnimation {
            extensions.removeAll { discoveredExtension in
                installedExtensions.contains { $0.bundleIdentifier == discoveredExtension.bundleIdentifier }
            }
        }

        try? await Task.sleep(for: .seconds(5))
        if let lastUrlSearched {
            await findExtensionsInFolder(lastUrlSearched)
        }
    }
}

// MARK: - Extension Detail

private struct DetailedExtensionView: View {

    let safariExtension: SafariExtension
    let profile: BrowserProfile
    let isInstalled: Bool
    let didInstall: () -> Void
    let didUninstall: () -> Void

    /// Read from the extension's `manifest.json` to show its version, description and permissions.
    @State private var webExtension: WKWebExtension?
    @State private var isLoadingManifest: Bool = true
    @State private var showUninstallConfirmation: Bool = false

    @State private var error: String?
    @State private var showError: Bool = false

    var body: some View {
        Form {
            Section {
                header

                if let description = webExtension?.displayDescription, !description.isEmpty {
                    Text(description)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if isInstalled && safariExtension.bundleIdentifier == BitwardenPasskeyHelp.bundleIdentifier {
                Section("Passkeys") {
                    BitwardenPasskeyHelp()
                }
            }

            Section("Details") {
                LabeledContent("Bundle Identifier") {
                    Text(safariExtension.bundleIdentifier)
                        .textSelection(.enabled)
                }

                LabeledContent("Location") {
                    HStack {
                        Text(safariExtension.url.path)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                            .help(safariExtension.url.path)

                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([safariExtension.url])
                        } label: {
                            Image(systemName: "folder")
                        }
                        .buttonStyle(.borderless)
                        .help("Show in Finder")
                    }
                }
            }

            permissionSections
        }
        .formStyle(.grouped)
        .task {
            await loadManifest()
        }
        .confirmationDialog(
            "Uninstall \(safariExtension.appName)?",
            isPresented: $showUninstallConfirmation
        ) {
            Button("Uninstall", role: .destructive) {
                uninstall()
            }
        } message: {
            Text("The extension and its data will be removed from ComfyPortal. The app it came from stays on your Mac.")
        }
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(nsImage: safariExtension.image)
                .resizable()
                .scaledToFit()
                .frame(width: 64, height: 64)

            VStack(alignment: .leading, spacing: 4) {
                Text(webExtension?.displayName ?? safariExtension.appName)
                    .font(.title2.bold())
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Label(
                        isInstalled ? "Installed" : "Not Installed",
                        systemImage: isInstalled ? "checkmark.circle.fill" : "arrow.down.circle"
                    )
                    .foregroundStyle(isInstalled ? Color.green : Color.secondary)

                    if let version = webExtension?.displayVersion {
                        Text("Version \(version)")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.callout)
            }

            Spacer()

            if isInstalled {
                Button("Uninstall...") {
                    showUninstallConfirmation = true
                }
            } else {
                Button("Install") {
                    install()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var permissionSections: some View {
        if isLoadingManifest {
            Section("Permissions") {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Reading extension...")
                        .foregroundStyle(.secondary)
                }
            }
        } else if let webExtension {
            Section("Permissions") {
                let permissions = webExtension.requestedPermissions
                    .map(\.rawValue)
                    .sorted()

                if permissions.isEmpty {
                    Text("No special permissions")
                        .foregroundStyle(.secondary)
                }

                ForEach(permissions, id: \.self) { permission in
                    Label(permission, systemImage: "checkmark.shield")
                }
            }

            Section("Website Access") {
                let matchPatterns = webExtension.allRequestedMatchPatterns
                    .sorted { $0.string < $1.string }

                if matchPatterns.isEmpty {
                    Text("Does not ask to read websites")
                        .foregroundStyle(.secondary)
                } else if matchPatterns.contains(where: { $0.matchesAllURLs || $0.matchesAllHosts }) {
                    Label("All websites", systemImage: "globe")
                } else {
                    ForEach(matchPatterns, id: \.string) { matchPattern in
                        Label(matchPattern.string, systemImage: "globe")
                    }
                }
            }

            if !webExtension.errors.isEmpty {
                Section("Warnings") {
                    ForEach(Array(webExtension.errors.enumerated()), id: \.offset) { _, error in
                        Label(error.localizedDescription, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }
            }
        } else {
            Section("Permissions") {
                Text("Could not read this extension's manifest.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// Installed extensions already point at their copied `Resources/` folder,
    /// discovered ones point at the `.appex`, so use its `Contents/Resources/`.
    private func loadManifest() async {
        defer { isLoadingManifest = false }

        let resourcesURL = isInstalled
            ? safariExtension.url
            : WebExtensionInstaller.resourcesFolder(for: safariExtension.url)
        guard let resourcesURL else { return }

        webExtension = try? await WKWebExtension(resourceBaseURL: resourcesURL)
    }

    private func install() {
        guard WebExtensionInstaller.installWebExtension(safariExtension, for: profile) else {
            error = "Could not install \(safariExtension.appName)."
            showError = true
            return
        }

        /// `loadExtensionSync()` only runs once per launch, so call the async loader directly.
        /// It skips extensions that are already loaded.
        if profile.isDefault {
            Task {
                await WebExtensionHostStore.shared.host(for: profile).loadExtension()
            }
        }
        didInstall()
    }

    private func uninstall() {
        guard WebExtensionInstaller.uninstallWebExtension(safariExtension, for: profile) else {
            error = "Could not uninstall \(safariExtension.appName)."
            showError = true
            return
        }

        guard profile.isDefault else {
            didUninstall()
            return
        }

        Task {
            do {
                try await WebExtensionHostStore.shared.host(for: profile).unloadExtensionAndRemoveItsData(safariExtension.bundleIdentifier)
                didUninstall()
            } catch {
                self.error = error.localizedDescription
                self.showError = true
            }
        }
    }
}

// MARK: - Suggested Extension Detail

private struct SuggestedExtensionDetailView: View {

    let suggestedExtension: SuggestedExtension

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    Image(systemName: suggestedExtension.symbolName)
                        .font(.system(size: 36))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 64, height: 64)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(suggestedExtension.name)
                            .font(.title2.bold())
                            .lineLimit(1)
                        Text(suggestedExtension.developer)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button("View in App Store") {
                        NSWorkspace.shared.open(suggestedExtension.appStoreURL)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(.vertical, 4)

                Text(suggestedExtension.summary)
                    .foregroundStyle(.secondary)
            }

            Section("How to Add") {
                Label("Download the app from the App Store.", systemImage: "1.circle")
                Label("Go to Add Extensions and scan your Applications folder.", systemImage: "2.circle")
                Label("Select the extension and click Install.", systemImage: "3.circle")
            }
        }
        .formStyle(.grouped)
    }
}

#Preview {
    NavigationStack {
        ExtensionSettingsView()
    }
    .frame(width: 860, height: 600)
}
