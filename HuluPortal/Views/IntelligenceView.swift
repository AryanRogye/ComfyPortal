//
//  IntelligenceView.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 9/3/26.
//

import SwiftUI

struct IntelligenceView: View {

    @ObservedObject var currentTab: WebViewModel
    @State private var pageSnapshot: PageSnapshot?

    @State private var error: String?
    @State private var showError: Bool = false

    var body: some View {
        ScrollView {
            VStack {
                Button("Load Page Snapshot") {
                    PageSnapshotService.getPageSnapshot(webView: currentTab.webView) { snapshot in
                        if let error = snapshot.error {
                            Task { @MainActor in
                                self.error = error.localizedDescription
                                self.showError = true
                                return
                            }
                        }
                        Task { @MainActor in
                            self.pageSnapshot = snapshot
                        }
                    }
                }
                if let pageSnapshot {
                    Text(pageSnapshot.snapshot)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 100)
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
    }
}
