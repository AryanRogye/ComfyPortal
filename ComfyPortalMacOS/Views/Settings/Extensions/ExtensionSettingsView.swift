//
//  ExtensionSettingsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/24/26.
//

import SwiftUI
import UniformTypeIdentifiers

struct ExtensionSettingsView: View {

    @State private var findExtensionsInFolder: Bool = false
    @State private var isFindingExtensions: Bool = false
    @State private var isFindingInstalledExtensions: Bool = false

    @State private var error: String?
    @State private var showError: Bool = false

    // TODO: Fake data for testing the layout, replace with `[]` when done.
    @State private var installedExtensions: [SafariExtension] = []
    @State private var extensions: [SafariExtension] = [
//        .init(
//            appName: "uBlock Origin Lite",
//            url: URL(fileURLWithPath: "/Applications/uBlock Origin Lite.app/Contents/PlugIns/uBlock Origin Lite Extension.appex"),
//            image: NSImage(systemSymbolName: "shield.lefthalf.filled", accessibilityDescription: nil)!
//        ),
//        .init(
//            appName: "Bitwarden",
//            url: URL(fileURLWithPath: "/Applications/Bitwarden.app/Contents/PlugIns/safari.appex"),
//            image: NSImage(systemSymbolName: "lock.shield", accessibilityDescription: nil)!
//        ),
    ]

    @State private var selectedExtension: SafariExtension?

    private var allExtensions: [SafariExtension] {
        installedExtensions + extensions
    }

    @State private var lastUrlSearched: URL?

    var body: some View {

        ScrollView {
            Form {
                VStack(alignment: .leading, spacing: 16) {

                    HStack {
                        Text("Find Extensions In Folder")

                        Spacer()

                        Button("Find") {
                            findExtensionsInFolder = true
                        }
                    }

                    HStack(spacing: 0) {
                        ScrollView {
                            VStack(alignment: .leading) {
                                ForEach(allExtensions) { `extension` in
                                    Button {
                                        selectedExtension = `extension`
                                    } label: {
                                        HStack {
                                            Image(nsImage: `extension`.image)
                                                .resizable()
                                                .frame(width: 30, height: 30)
                                            Text(`extension`.appName)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .contentShape(.rect)
                                    }
                                    .buttonStyle(.plain)
                                }

                                if isFindingExtensions || isFindingInstalledExtensions {
                                    ProgressView()
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .padding()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .background(.quaternary, in: .rect(cornerRadius: 12))
                    .clipShape(.rect(cornerRadius: 12))
                }
                .padding(.horizontal)
                .padding(.top)
            }
        }
        .navigationDestination(item: $selectedExtension) { safariExtension in
            DetailedExtensionView(
                safariExtension: safariExtension,
                cameFromInstalled: installedExtensions.contains(safariExtension)
            ) {
                self.selectedExtension = nil
                Task {
                    await reloadAfterInstallOrUninstall()
                }
            }
        }
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task {
                        await getInstalledExtensions()
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(isFindingInstalledExtensions)
            }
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
    }

    private func findExtensionsInFolder(_ url: URL) async {
        if isFindingExtensions { return }
        isFindingExtensions = true
        defer { isFindingExtensions = false }

        self.lastUrlSearched = url
        let foundExtensions = await WebExtensionDiscovery.discover(in: url)
        withAnimation {
            extensions = foundExtensions
        }
    }

    private func getInstalledExtensions() async {

        if isFindingInstalledExtensions { return }

        isFindingInstalledExtensions = true
        defer { isFindingInstalledExtensions = false }

        let foundInstalledExtensions = await WebExtensionDiscovery.installedExtensions()
        withAnimation {
            installedExtensions = foundInstalledExtensions
        }
    }

    /// Refreshes both lists after an install or uninstall without flashing them empty.
    ///
    /// The installed list is a quick read of Application Support, so it goes first.
    /// The folder rescan can walk all of `/Applications`, so it goes last, and the old
    /// rows stay on screen until it finishes.
    private func reloadAfterInstallOrUninstall() async {
        await getInstalledExtensions()

        /// Hide a just-installed extension from the discovered list right away instead of
        /// showing it twice until the rescan finishes.
        withAnimation {
            extensions.removeAll { discoveredExtension in
                installedExtensions.contains { $0.appName == discoveredExtension.appName }
            }
        }

        try? await Task.sleep(for: .seconds(5))
        if let lastUrlSearched {
            await findExtensionsInFolder(lastUrlSearched)
        }
    }
}

private struct DetailedExtensionView: View {

    let safariExtension: SafariExtension
    let cameFromInstalled: Bool
    let dismiss: () -> Void

    @State private var error: String?
    @State private var showError: Bool = false

    var body: some View {
        VStack(alignment: .leading) {
            HStack(alignment: .top) {
                Image(nsImage: safariExtension.image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 100, height: 100)
                VStack(alignment: .leading) {
                    Text(safariExtension.appName)
                        .font(.body)
                        .fontWeight(.bold)
                    Text(safariExtension.url.path)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                        .help(safariExtension.url.path)
                    if cameFromInstalled {
                        Button("Uninstall") {
                            if WebExtensionInstaller.uninstallWebExtension(safariExtension) {
                                do {
                                    try WebExtensionHost.shared.unloadExtension(safariExtension.bundleIdentifier)
                                    dismiss()
                                } catch {
                                    self.error = error.localizedDescription
                                    self.showError = true
                                }
                            }
                        }
                    } else {
                        Button("Install") {
                            if WebExtensionInstaller.installWebExtension(safariExtension) {
                                WebExtensionHost.shared.loadExtensionSync()
                                dismiss()
                            }
                        }
                    }
                }
                .padding(.top)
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
    }
}

#Preview {
    NavigationStack {
        ExtensionSettingsView()
    }
}
