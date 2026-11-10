//
//  NotesHeader.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/17/26.
//


import SwiftUI

struct NotesHeader: View {

    let onCreate: () -> Void
    let onClose: () -> Void
    let onTriggeredFlashcards: () -> Void
    @Binding var selectedNote: UserNote?
    @Bindable var vm: NotesViewModel

    @State private var error: String?
    @State private var showError: Bool = false

    var body: some View {
        HStack {
            Text(vm.isSaving ? "Saving" : "Your notes")
                .font(.title3.weight(.semibold))

            if vm.isSaving {
                ProgressView()
                    .controlSize(.small)
            }

            if let selectedNote {
                Button("Flashcards", action: onTriggeredFlashcards)
            }

            Spacer()

            if selectedNote != nil, let notesController = vm.notesController {
                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.borderless)
                .help("Close Note")
                .accessibilityLabel("Close Note")
            } else {
                /// Create Note View
                Button {
                    onCreate()
                } label: {
                    Image(systemName: "square.and.pencil")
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
