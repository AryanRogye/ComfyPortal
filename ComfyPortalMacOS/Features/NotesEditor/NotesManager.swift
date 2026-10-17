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
    }

    public func sync() {
        notes = notesStore.getNotes()
    }

    public func createNote(named name: String) throws {
        guard let note = notesStore.createNewNote(withName: name) else {
            throw NotesError.errorCreatingNote("Unkown Error")
        }
        notes.append(note)
    }

    public func updateUserNote(note: UserNote, with content: String) -> Bool {
        return notesStore.update(note, withContent: content)
    }
}
