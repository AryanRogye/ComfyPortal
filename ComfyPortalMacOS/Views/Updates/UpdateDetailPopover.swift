//
//  UpdateDetailPopover.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/24/26.
//

import SwiftUI
import Sparkle

struct UpdateDetailPopover: View {
    @Bindable var updaterVM: UpdaterViewModel
    let appcast: SUAppcastItem
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Update Available")
                .font(.headline)

            Text("Version: \(appcast.displayVersionString)")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text("Build: \(appcast.versionString)")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if appcast.isCriticalUpdate {
                Label("Critical Update", systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(.red)
            }

            if let url = appcast.releaseNotesURL {
                Link("Release Notes", destination: url)
            }

            Divider()

            HStack {
                Button("Skip") {
                    onClose()
                    updaterVM.completeUpdateFound(choice: .skip)
                }
                .controlSize(.small)
                Button("Later") {
                    onClose();
                    updaterVM.completeUpdateFound(choice: .dismiss)
                }
                .controlSize(.small)
                Spacer()
                Button("Install") {
                    onClose();
                    updaterVM.completeUpdateFound(choice: .install)
                }
                .controlSize(.small)
            }
        }
        .padding()
        .frame(width: 220)
    }
}
