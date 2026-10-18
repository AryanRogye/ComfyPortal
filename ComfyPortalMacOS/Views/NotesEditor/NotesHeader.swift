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

    @State private var isSaving: Bool = false

    var body: some View {
        HStack {
            Text(isSaving ? "Saving" : "Your notes").font(.title3.weight(.semibold))

            if isSaving {
                ProgressView()
                    .controlSize(.small)
            }

            Spacer()

            if selectedNote != nil, let notesController = vm.notesController {
                Button {
                    self.isSaving = true
                    notesController.requestSave()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        self.selectedNote = nil
                        self.isSaving = false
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
                }
                .buttonStyle(.borderless)
                .help("Create a note")
                .accessibilityLabel("Create a note")
            }
        }
        .animation(.spring, value: isSaving)
    }
}
