//
//  UpdateSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/24/26.
//

import SwiftUI
import Sparkle

struct UpdateSettings: View {

    var body: some View {
        ScrollView {
            Form {
                VStack(alignment: .leading, spacing: 16) {
                    HeaderImageInfo()
                        .padding(.vertical, 12)

                    AppInfo()
                        .padding(.vertical, 12)

                    AppUpdates()
                        .padding(.vertical, 12)

                }
                .padding(.horizontal)
                .padding(.top)
            }
        }
    }
}

private struct HeaderImageInfo: View {
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                appImage
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center) {
                    Text("ComfyPortal")
                        .font(.title)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    Button {
                        if let url = URL(string: "https://github.com/AryanRogye/ComfyPortalPublic") {
                            NSWorkspace.shared.open(
                                [url],
                                withApplicationAt: Bundle.main.bundleURL,
                                configuration: NSWorkspace.OpenConfiguration()
                            )
                        }
                    } label: {
                        Label("View on GitHub", systemImage: "link")
                    }
                    .buttonStyle(.link)
                    .font(.system(size: 13, weight: .medium))
                    .padding(.leading)
                }

                Text("Fast, lightweight web browser for macOS focused on simplicity, performance, and a clean browsing experience.")
                    .minimumScaleFactor(0.5)
                    .lineLimit(3)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity)
    }

    // MARK: - App Icon
    private var appImage: some View {
        Image(nsImage: NSApp.applicationIconImage)
            .resizable()
            .frame(width: 64, height: 64)
            .cornerRadius(12)
    }
}

private struct AppInfo: View {
    var body: some View {
        VStack {
            HStack {
                Text("Version:")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.primary)
                Spacer()
                appVersion
            }
            .padding(.horizontal)

            Divider().padding(.vertical, 8)

            HStack {
                Text("Build:")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.primary)
                Spacer()
                appBuild
            }
            .padding(.horizontal)
        }
    }

    // MARK: - App Version Number
    private var appVersion: some View {
        Text("\(Bundle.main.versionNumber)")
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(.primary)
    }

    // MARK: - App Build Number
    private var appBuild: some View {
        Text("\(Bundle.main.buildNumber)")
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(.primary)
    }

}

private struct AppUpdates: View {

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

#Preview {
    UpdateSettings()
        .environment(UpdateController())
}
