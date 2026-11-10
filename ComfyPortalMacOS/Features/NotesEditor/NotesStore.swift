import Foundation

final class NotesStore {
    private let folderURL: URL
    private let fileManager = FileManager.default

    init(folderName: String, in url: URL) {
        folderURL = url.appendingPathComponent(folderName, isDirectory: true)
    }

    /// Function Ensures Folder Exists
    func ensureFolderExists() {
        do {
            try createFolder()
        } catch {
            NSLog("Could not create notes folder: %@", error.localizedDescription)
        }
    }

    func getNotes() -> [UserNote] {
        guard let urls = try? fileManager.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: [.isRegularFileKey]
        ) else {
            return []
        }

        return urls.compactMap(loadNote)
    }

    func createNewNote(withName name: String) throws -> UserNote {
        try makeSureNoteNameisValid(name)
        try createFolder()

        let noteURL = folderURL.appendingPathComponent(name + ".md")
        let flashcardURL = folderURL.appendingPathComponent(name + ".json")

        guard !fileManager.fileExists(atPath: flashcardURL.path) else {
            throw CocoaError(.fileWriteFileExists)
        }

        // Exclusive writes prevent existing notes or flashcards from being overwritten.
        try Data().write(to: noteURL, options: .withoutOverwriting)
        do {
            let data = try encodeFlashcards([])
            try data.write(to: flashcardURL, options: .withoutOverwriting)
        } catch {
            try? fileManager.removeItem(at: noteURL)
            throw error
        }

        return UserNote(name: name, url: noteURL, flashcardUrl: flashcardURL, content: "")
    }

    func update(_ note: UserNote) -> Bool {
        guard note.flashcardsWereRead else {
            NSLog("Could not save note: flashcards could not be read at %@", note.flashcardUrl.path)
            return false
        }

        do {
            let flashcardData = try encodeFlashcards(note.flashcards)
            try flashcardData.write(to: note.flashcardUrl, options: .atomic)
            try note.content.write(to: note.url, atomically: true, encoding: .utf8)
            return true
        } catch {
            NSLog("Could not save note: %@", error.localizedDescription)
            return false
        }
    }

    func delete(_ note: UserNote) throws {
        // Keep the note visible if removing its sidecar fails.
        if fileManager.fileExists(atPath: note.flashcardUrl.path) {
            try fileManager.removeItem(at: note.flashcardUrl)
        }
        try fileManager.removeItem(at: note.url)
    }

    private func loadNote(at url: URL) -> UserNote? {
        guard isRegularMarkdownFile(url), let content = try? String(contentsOf: url, encoding: .utf8) else {
            return nil
        }

        let flashcardURL = url.deletingPathExtension().appendingPathExtension("json")
        let note = UserNote(
            name: url.deletingPathExtension().lastPathComponent,
            url: url,
            flashcardUrl: flashcardURL,
            content: content
        )

        guard fileManager.fileExists(atPath: flashcardURL.path) else {
            return note
        }

        do {
            note.flashcards = try decodeFlashcards(atPath: flashcardURL)
        } catch {
            note.flashcardsWereRead = false
            NSLog("Could not read flashcards at %@: %@", flashcardURL.path, error.localizedDescription)
        }

        return note
    }

}

// MARK: - Helpers
extension NotesStore {

    /// Function creates the base folder required
    private func createFolder() throws {
        try fileManager.createDirectory(at: folderURL, withIntermediateDirectories: true)
    }

    /// Function encodes flashcards
    private func encodeFlashcards(_ flashcards: [FlashCard]) throws -> Data {
        try JSONEncoder().encode(FlashcardFile(flashcards: flashcards))
    }

    /// Function decodes flashcards
    private func decodeFlashcards(atPath url: URL) throws -> [FlashCard] {
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(FlashcardFile.self, from: data).flashcards
    }

    private func makeSureNoteNameisValid(_ name: String) throws {
        let invalidCharacters = CharacterSet(charactersIn: "/:\0")
        let isBlank = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let isReserved = name == "." || name == ".."

        guard !isBlank, !isReserved, name.rangeOfCharacter(from: invalidCharacters) == nil else {
            throw NSError(
                domain: "com.comfyportal.notes",
                code: 1001,
                userInfo: [NSLocalizedDescriptionKey: "Please enter a valid note name."]
            )
        }
    }

    private func isRegularMarkdownFile(_ url: URL) -> Bool {
        let isMarkdownExtension = url.pathExtension == "md"
        let isRegularFile = (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
        return isMarkdownExtension && isRegularFile
    }
}
