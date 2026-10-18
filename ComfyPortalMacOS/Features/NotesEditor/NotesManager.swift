//
//  NotesManager.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

import Foundation
import AppKit

enum NotesError: LocalizedError {
    case errorCreatingNote(String)

    var errorDescription: String? {
        switch self {
        case .errorCreatingNote(let string):
            "Error Creating Note: \(string)"
        }
    }
}

extension UserNote: Identifiable {
    public var id: URL {
        url
    }
}

@Observable
@MainActor
public final class NotesManager {

    private let applicationSupportUrl: URL
    private let folderName: String = "ComfyPortalNotes"
    private let notesStore: NotesStore
    private(set) var notes: [UserNote] = []

    public init(url: URL = URL.applicationSupportDirectory.appending(path: "ComfyPortal", directoryHint: .isDirectory)) {
        self.applicationSupportUrl = url
        self.notesStore = .init(folderName: folderName, in: applicationSupportUrl)
        self.notesStore.ensureFolderExists()
        sync()
    }

    public func sync() {
        notes = notesStore.getNotes()
    }

    @discardableResult
    public func createNote(named name: String) throws -> UserNote {
        let note = try notesStore.createNewNote(withName: name)
        notes.append(note)
        return note
    }

    @discardableResult
    public func updateUserNote(note: UserNote) -> Bool {
        return notesStore.update(note)
    }

    public func deleteNote(note: UserNote) throws {
        try notesStore.delete(note)
        notes.removeAll(where: { $0.id == note.id })
    }
}
