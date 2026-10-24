import Foundation
import Testing
@testable import ComfyPortal

@MainActor
struct ComfyPortalNotesTests {
    private func withManager(_ body: (NotesManager, URL) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory
            .appending(path: "ComfyPortalNotesTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try body(NotesManager(url: root), root.appending(path: "ComfyPortalNotes", directoryHint: .isDirectory))
    }

    @Test func createsNotesFolder() throws {
        try withManager { _, folder in
            var isDirectory: ObjCBool = false
            #expect(FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory))
            #expect(isDirectory.boolValue)
        }
    }

    @Test func syncLoadsOnlyMarkdownFiles() throws {
        try withManager { manager, folder in
            try "# First".write(to: folder.appending(path: "First.md"), atomically: true, encoding: .utf8)
            try "ignore".write(to: folder.appending(path: "Other.txt"), atomically: true, encoding: .utf8)
            try FileManager.default.createDirectory(at: folder.appending(path: "Folder.md"), withIntermediateDirectories: true)

            manager.sync()

            #expect(manager.notes.map(\.name) == ["First"])
            #expect(manager.notes.first?.url == folder.appending(path: "First.md"))
        }
    }

    @Test func createNoteWritesEmptyMarkdownFile() throws {
        try withManager { manager, folder in
            try manager.createNote(named: "Draft")
            let file = folder.appending(path: "Draft.md")

            #expect(FileManager.default.fileExists(atPath: file.path))
            #expect(try String(contentsOf: file, encoding: .utf8) == "")
            manager.sync()
            #expect(manager.notes.map(\.name) == ["Draft"])
        }
    }

    @Test func duplicateNameDoesNotOverwriteExistingContent() throws {
        try withManager { manager, folder in
            let file = folder.appending(path: "Draft.md")
            try "keep me".write(to: file, atomically: true, encoding: .utf8)

            #expect(throws: NotesError.self) { try manager.createNote(named: "Draft") }
            #expect(try String(contentsOf: file, encoding: .utf8) == "keep me")
        }
    }

    @Test func updatePersistsContent() throws {
        try withManager { manager, folder in
            try manager.createNote(named: "Draft")
            manager.sync()
            let note = try #require(manager.notes.first)

            note.content = "# Updated\nUnicode: 📝"

            #expect(manager.updateUserNote(note: note))
            #expect(try String(contentsOf: folder.appending(path: "Draft.md"), encoding: .utf8) == "# Updated\nUnicode: 📝")
        }
    }

    @Test func createNoteUpdatesVisibleNotesImmediately() throws {
        try withManager { manager, _ in
            try manager.createNote(named: "Draft")

            #expect(manager.notes.map(\.name) == ["Draft"])
        }
    }

    @Test func noteNameCannotEscapeNotesFolder() throws {
        try withManager { manager, folder in
            let escapedFile = folder.deletingLastPathComponent().appending(path: "Outside.md")

            #expect(throws: NotesError.self) { try manager.createNote(named: "../Outside") }
            #expect(!FileManager.default.fileExists(atPath: escapedFile.path))
        }
    }
}
