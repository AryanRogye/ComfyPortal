//
//  NotesHeader.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/17/26.
//


import SwiftUI

struct NotesHeader: View {

    @Binding var isCreating: Bool
    @Binding var selectedNote: UserNote?
    @Bindable var vm: NotesViewModel

    @State private var error: String?
    @State private var showError: Bool = false

    var body: some View {
        HStack(alignment: .center) {
            Text(vm.isSaving ? "Saving" : "Notes").font(.title3.weight(.semibold))

            if vm.isSaving {
                ProgressView()
                    .controlSize(.small)
            }

            Spacer()

            if selectedNote != nil, let notesController = vm.notesController {
                Button {
                    if vm.isSaving { return }
                    Task {
                        self.vm.isSaving = true
                        defer { vm.isSaving = false }
                        do {
                            try await notesController.requestSave()
                            self.selectedNote = nil
                            self.vm.notesController = nil
                        } catch {
                            self.error = error.localizedDescription
                            self.showError = true
                        }
                    }
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless)
                .help("Close Note")
                .accessibilityLabel("Close Note")
            } else {
                /// Create Note View
                Button {
                    isCreating = true
                } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .help("Create a note")
                .accessibilityLabel("Create a note")
            }
        }
        .animation(.spring, value: vm.isSaving)
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
    }
}
