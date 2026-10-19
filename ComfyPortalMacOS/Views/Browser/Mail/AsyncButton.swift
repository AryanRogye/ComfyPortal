//
//  AsyncButton.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/30/26.
//

import SwiftUI

struct AsyncButton<Label: View>: View {

    @Binding var shouldDisable: Bool
    @Binding var error: String?
    @Binding var showError: Bool

    let action: () async throws -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Button {
            Task {
                shouldDisable = true
                defer { shouldDisable = false }
                do {
                    try await action()
                } catch {
                    self.error = error.localizedDescription
                    self.showError = true
                }
            }
        } label: {
            label
        }
        .disabled(shouldDisable)
    }
}
