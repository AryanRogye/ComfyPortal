//
//  NotesListsView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/17/26.
//

import SwiftUI

struct NotesListsView: View {

    @Bindable var notesManager: NotesManager
    @Binding var isCreating: Bool
    let onSelect: (UserNote) -> Void
    let onDelete: (UserNote) -> Void

    var notes: [UserNote] {
        notesManager.notes
    }

    @State private var search = ""

    @State private var error: String?
    @State private var showError: Bool = false

    private var matches: [UserNote] {
        notes.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.content.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        VStack(spacing: 0) {
            if notes.isEmpty {
                EmptyNotesView { isCreating = true }
            } else {
                NotesPickerPane(
                    notes: matches,
                    search: $search,
                    onSelect: onSelect,
                    onDelete: onDelete
                )
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 430)
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
        .sheet(isPresented: $isCreating) {
            NewNoteSheet { title in
                do {
                    try notesManager.createNote(named: title)
                    isCreating = false
                    search = ""
                } catch {
                    isCreating = false
                    self.error = error.localizedDescription
                    self.showError = true
                }
            }
        }
    }
}

private struct NotesPickerPane: View {
    let notes: [UserNote]
    @Binding var search: String
    let onSelect: (UserNote) -> Void
    let onDelete: (UserNote) -> Void

    var body: some View {
        VStack(spacing: 0) {
            TextField("Search notes", text: $search)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 14)

            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(notes) { note in
                        Button { onSelect(note) } label: {
                            NoteRow(note: note) {
                                onDelete(note)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(note.name)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 16)
            }
            .overlay {
                if notes.isEmpty {
                    ContentUnavailableView.search(text: search)
                }
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }
}

private struct NoteRow: View {
    let note: UserNote
    let onDelete: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(note.name)
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                    Spacer()

                    Button {
                        onDelete()
                    } label: {
                        Image(systemName: "trash")
                    }
                }
                Text(note.content)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(.clear)
        }
        .contentShape(Rectangle())
    }
}

private struct EmptyNotesView: View {
    let create: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "note.text")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(.secondary)
                .frame(width: 92, height: 92)
                .background(Color.accentColor.opacity(0.09), in: RoundedRectangle(cornerRadius: 24))
            VStack(spacing: 7) {
                Text("A place for your thoughts").font(.title2.weight(.semibold))
                Text("Start with a name. You can fill in the rest as you go.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button("Create your first note", action: create)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct NewNoteSheet: View {

    @Environment(\.dismiss) private var dismiss
    @FocusState private var titleFocused: Bool
    @State private var title = ""
    let createNote: (String) -> Void

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {

            Text("New note")
                .font(
                    .title2.weight(.semibold)
                )

            Text("Give this note a name to get started.")
                .foregroundStyle(.secondary)

            TextField("Note name", text: $title)
                .textFieldStyle(.roundedBorder)
                .focused($titleFocused)
                .onSubmit(create)

            HStack {
                Spacer()

                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Create note", action: create)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(trimmedTitle.isEmpty)
            }
        }
        .padding(28)
        .frame(width: 300)
        .onAppear { titleFocused = true }
    }

    private func create() {
        guard !trimmedTitle.isEmpty else { return }
        createNote(trimmedTitle)
        dismiss()
    }
}
