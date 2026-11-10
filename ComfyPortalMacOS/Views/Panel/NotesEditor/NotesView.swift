//
//  NotesView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

import SwiftUI
import AppKit
import WebKit

struct NotesView: View {

    @Bindable var notesManager: NotesManager
    @Bindable var vm = NotesViewModel()
    @State private var selectedNote: UserNote?
    @State private var isCreating = false

    @State private var error: String?
    @State private var showError: Bool = false

    @State private var deleteNote: UserNote?
    @State private var showDeletePrompt: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            NotesHeader(
                onCreate: { isCreating = true },
                onClose: closeNotes,
                onTriggeredFlashcards: triggerFlashcards,
                selectedNote: $selectedNote,
                vm: vm
            )
            .padding(.horizontal, 20)
            .padding(.vertical, 18)

            divider

            if let selectedNote {
                notesView(selectedNote: selectedNote)
            } else {
                NotesListsView(
                    notesManager: notesManager,
                    isCreating: $isCreating,
                    onSelect: { note in
                        self.selectedNote = note
                    },
                    onDelete: { note in
                        self.deleteNote = note
                        self.showDeletePrompt = true
                    }
                )
                .modifier(
                    NotesDeleteAlertModifier(
                        notesManager: notesManager,
                        showDeletePrompt: $showDeletePrompt,
                        deleteNote: $deleteNote,
                        error: $error,
                        showError: $showError
                    )
                )
                .alert(isPresented: $showError) {
                    Alert(
                        title: Text("Error"),
                        message: Text("\(error, default: "Unknown Error")")
                    )
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    // MARK: - Dividier
    private var divider: some View {
        Rectangle()
            .fill(.gray.opacity(0.3))
            .frame(maxWidth: .infinity)
            .frame(height: 1)
    }

    @ViewBuilder
    private func notesView(selectedNote: UserNote) -> some View {
        Group {
            if let v = WebNotesView(
                userNote: selectedNote,
                onSave: { userNote in
                    self.notesManager.updateUserNote(note: userNote)
                },
                onSaveFailure: {
                    self.error = "Could not save the note. Your changes are still open."
                    self.showError = true
                },
                onReady: { controller in
                    vm.notesController = controller
                }
            ) {
                v
            } else {
                Text("Cant Load Notes View")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .alert(isPresented: $showError) {
            Alert(title: Text("Save Failed"), message: Text(error ?? "Could not save the note."))
        }
    }

    private func triggerFlashcards() {
        guard let selectedNote else { return }
    }

    private func closeNotes() {
        if vm.isSaving { return }
        if selectedNote != nil, let notesController = vm.notesController {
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
        }
    }
}


private struct NotesDeleteAlertModifier: ViewModifier {

    @Bindable var notesManager: NotesManager
    @Binding var showDeletePrompt: Bool
    @Binding var deleteNote: UserNote?
    @Binding var error: String?
    @Binding var showError: Bool

    func body(content: Content) -> some View {
        content
            .alert("Delete Note?", isPresented: $showDeletePrompt) {
                Button("Cancel", role: .cancel) {
                    deleteNote = nil
                }

                Button("Delete", role: .destructive) {
                    guard let note = deleteNote else { return }

                    do {
                        try notesManager.deleteNote(note: note)
                    } catch {
                        self.error = error.localizedDescription
                        self.showError = true
                    }

                    deleteNote = nil
                }
            } message: {
                Text("Are you sure you want to delete this note? This action cannot be undone.")
            }
    }
}
