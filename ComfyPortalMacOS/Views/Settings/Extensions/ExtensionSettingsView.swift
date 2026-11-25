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
                                ForEach(allExtensions, id: \.self) { `extension` in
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
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .padding()
                        if let selectedExtension {
                            Divider()
                            VStack(alignment: .leading) {
                                Text(selectedExtension.appName)
                                    .font(.title)
                                    .padding(.leading)
                                Divider()


                                if installedExtensions.contains(selectedExtension) {
                                    Button("Uninstall") {}
                                } else {
                                    Button("Install") {
                                        if WebExtensionInstaller.installWebExtension(selectedExtension) {
                                            Task {
                                                extensions.removeAll(where: {
                                                    $0.appName == selectedExtension.appName &&
                                                    $0.url == selectedExtension.url &&
                                                    $0.id == selectedExtension.id
                                                })
                                                await getInstalledExtensions()
                                            }
                                        }
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .background(.quaternary, in: .rect(cornerRadius: 12))
                    .clipShape(.rect(cornerRadius: 12))
                }
                .padding(.horizontal)
                .padding(.top)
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

            if isFindingExtensions { return }


            switch result {
            case .success(let url):
                Task {
                    isFindingExtensions = true
                    defer { isFindingExtensions = false }

                    extensions = await WebExtensionDiscovery.discover(in: url)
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

    private func getInstalledExtensions() async {

        if isFindingInstalledExtensions { return }

        isFindingInstalledExtensions = true
        defer { isFindingInstalledExtensions = false }

        installedExtensions = await WebExtensionDiscovery.installedExtensions()
    }
}

#Preview {
    ExtensionSettingsView()
}
