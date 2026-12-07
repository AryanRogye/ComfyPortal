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

    /// Notes matching the search, most recently edited first.
    /// Each date is read from disk once up front, since sorting compares every note several times.
    private var matches: [UserNote] {
        notes
            .filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.content.localizedCaseInsensitiveContains(search) }
            .map { (note: $0, date: $0.modificationDate ?? .distantPast) }
            .sorted { $0.date > $1.date }
            .map(\.note)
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

    /// The row under the mouse. Kept here (not in each row) so a row can hide its
    /// divider when the row below it is hovered, otherwise that divider cuts into
    /// the top of the hover highlight.
    @State private var hoveredNoteID: URL?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("Search notes", text: $search)
                    .textFieldStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(.quaternary, in: .rect(cornerRadius: 8))
            .padding(.horizontal, 10)
            .padding(.top, 16)
            .padding(.bottom, 14)

            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(Array(zip(notes.indices, notes)), id: \.1.id) { index, note in
                        let nextNoteID = index + 1 < notes.count ? notes[index + 1].id : nil
                        Button { onSelect(note) } label: {
                            NoteRow(
                                note: note,
                                isHovering: hoveredNoteID == note.id,
                                showsDivider: nextNoteID != nil
                                    && hoveredNoteID != note.id
                                    && hoveredNoteID != nextNoteID,
                                onHover: { hovering in
                                    if hovering {
                                        hoveredNoteID = note.id
                                    } else if hoveredNoteID == note.id {
                                        // Only clear if we still own the hover; the next row's
                                        // enter can arrive before this row's exit.
                                        hoveredNoteID = nil
                                    }
                                },
                                onDelete: { onDelete(note) }
                            )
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
    let isHovering: Bool
    let showsDivider: Bool
    let onHover: (Bool) -> Void
    let onDelete: () -> Void

    private var previewText: String {
        let firstLine = note.content
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty } ?? ""
        return firstLine.replacing(/^#+\s*|^\-\s*|^\*\s*/, with: "")
    }

    /// Short, Apple Notes style label for when the note was last edited.
    ///
    /// Examples: "3:41 PM" (today), "Yesterday", "Monday" (within the last week),
    /// "Nov 19" (older, this year), "Nov 19, 2025" (a previous year).
    private static func shortModificationLabel(for date: Date, now: Date = .now) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return date.formatted(date: .omitted, time: .shortened)
        }
        if calendar.isDateInYesterday(date) {
            return String(localized: "Yesterday")
        }
        if let weekAgo = calendar.date(byAdding: .day, value: -6, to: calendar.startOfDay(for: now)),
           date >= weekAgo {
            return date.formatted(.dateTime.weekday(.wide))
        }
        if calendar.isDate(date, equalTo: now, toGranularity: .year) {
            return date.formatted(.dateTime.month(.abbreviated).day())
        }
        return date.formatted(.dateTime.month(.abbreviated).day().year())
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(note.name)
                            .font(.body.weight(.semibold))
                            .lineLimit(1)
                        Spacer()
                        if let modificationDate = note.modificationDate {
                            Text(Self.shortModificationLabel(for: modificationDate))
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                                .monospacedDigit()
                                .fixedSize()
                        }
                    }
                    Text(previewText)
                        .font(.subheadline.weight(.regular))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
            .contextMenu {
                Button("Delete", role: .destructive) {
                    onDelete()
                }
            }
            .onHover(perform: onHover)

            // Hidden with opacity instead of removed so rows don't shift height on hover.
            Divider()
                .opacity(showsDivider ? 1 : 0)
                .padding(.horizontal, 14)
        }
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(isHovering
                      ? AnyShapeStyle(.quaternary)
                      : AnyShapeStyle(.clear)
                )
        }
        .animation(.easeOut(duration: 0.1), value: isHovering)
        .animation(.easeOut(duration: 0.1), value: showsDivider)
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
