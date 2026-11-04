//
//  AppUpdates.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/24/26.
//

import SwiftUI
import Sparkle

struct AppUpdates: View {

    @Environment(UpdateController.self) var updateController
    @State private var automaticallyChecksForUpdates = false

    var body: some View {
        VStack {
            HStack {
                releaseNotes
                Spacer()
            }
            .padding([.horizontal, .top])


            Divider().padding(.vertical, 8)

            HStack {
                Text("Automatically check for updates ")
                    .font(.system(size: 13, weight: .medium))

                Spacer()

                Toggle("Automatically check for updates", isOn: $automaticallyChecksForUpdates)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
            .padding(.horizontal)

            Divider().padding(.vertical, 8)

            HStack {
                checkForUpdates
                Spacer()
            }
            .padding([.horizontal, .bottom])
        }
        .onReceive(updateController.updater.publisher(for: \.automaticallyChecksForUpdates)) { enabled in
            automaticallyChecksForUpdates = enabled
        }
        .onChange(of: automaticallyChecksForUpdates) { _, enabled in
            if updateController.updater.automaticallyChecksForUpdates != enabled {
                updateController.updater.automaticallyChecksForUpdates = enabled
            }
        }
    }

    // MARK: - Release Notes
    private var releaseNotes: some View {
        HStack {
            Text("Release Notes")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.primary)
            Spacer()
            Button("View") {
                if let url = URL(string: "https://github.com/AryanRogye/ComfyPortalPublic/releases/latest") {
                    NSWorkspace.shared.open(
                        [url],
                        withApplicationAt: Bundle.main.bundleURL,
                        configuration: NSWorkspace.OpenConfiguration()
                    )
                }
            }
            .buttonStyle(.link)
            .font(.system(size: 13))
        }
    }

    // MARK: - Check for Updates
    private var checkForUpdates: some View {
        HStack {
            Text("Check for Updates")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.primary)
            Spacer()
            Button("Check") {
                updateController.checkForUpdates()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .font(.system(size: 13, weight: .semibold))
            .keyboardShortcut("u", modifiers: [.command])
        }
        .padding(.vertical, 2)
    }

}
