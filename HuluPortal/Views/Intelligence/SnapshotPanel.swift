//
//  SnapshotPanel.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import SwiftUI

struct SnapshotPanel: View {
    @ObservedObject var currentTab: WebViewModel
    @State private var pageSnapshot: PageSnapshot?
    @State private var error: String?
    @State private var showError = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button("Load Page Snapshot") {
                PageSnapshotService.getPageSnapshot(webView: currentTab.webView) { snapshot in
                    if let error = snapshot.error {
                        Task { @MainActor in
                            self.error = error.localizedDescription
                            self.showError = true
                        }
                        return
                    }
                    Task { @MainActor in
                        self.pageSnapshot = snapshot
                    }
                }
            }
            .buttonStyle(.borderedProminent)

            if let pageSnapshot {
                Text(pageSnapshot.snapshot)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
            }
        }
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
    }
}
