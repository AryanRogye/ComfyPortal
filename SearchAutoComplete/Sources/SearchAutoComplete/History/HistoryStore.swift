//
//  HistoryStore.swift
//  SearchAutoComplete
//
//  Created by Aryan Rogye on 12/14/26.
//

import Foundation

/// Owns persistent local browsing history for omnibar suggestions.
///
/// This is intentionally separate from `SuggestionIndex`. The store is the
/// source of truth on disk; the index is only a bounded in-memory cache.
///
/// Example:
///     let historyStore = HistoryStore(folderName: "ComfyPortal")
///     await historyStore.load()
///     await historyStore.recordVisit(url: url, title: title)
public actor HistoryStore {

    public private(set) var recordsByURL: [String: HistoryRecord] = [:]
    private let fileURL: URL
    private let persistenceWriter = HistoryPersistenceWriter()
    private var pendingPersistTask: Task<Void, Never>?
    private var persistGeneration = 0

    /// Creates an in-memory history store.
    ///
    /// Call `load()` before recording visits when using persisted history.
    ///
    /// Example:
    ///     let emptyStore = HistoryStore(records: previewRecords)
    public init(
        fileURL: URL? = nil,
        folderName: String,
        fileManager: FileManager = .default,
        records: [HistoryRecord] = []
    ) {
        self.fileURL = fileURL ?? Self.defaultHistoryFileURL(fileManager: fileManager, folderName: folderName)
        self.recordsByURL = Dictionary(
            uniqueKeysWithValues: records.map { ($0.normalizedURL, $0) }
        )
    }
    
    /// Records a successful page visit and schedules a debounced disk write.
    ///
    /// Repeated visits update one `HistoryRecord` by normalized URL.
    ///
    /// Example:
    ///     await recordVisit(url: URL(string: "https://github.com")!, title: "GitHub")
    @discardableResult
    public func recordVisit(
        url: URL,
        title: String?,
        visitedAt: Date = .now
    ) -> HistoryRecord? {
        guard Self.shouldRecord(url) else { return nil }
        
        let key = HistoryRecord.normalizedKey(for: url)
        if var existing = recordsByURL[key] {
            existing.recordVisit(
                url: url,
                title: title,
                visitedAt: visitedAt
            )
            recordsByURL[key] = existing
        } else {
            recordsByURL[key] = HistoryRecord(
                url: url,
                title: title,
                visitedAt: visitedAt
            )
        }
        
        schedulePersist()
        return recordsByURL[key]
    }
    
    /// Returns the newest history records.
    ///
    /// Example:
    ///     `await recent(limit: 10)` is useful for showing suggestions on empty focus.
    public func recent(
        limit: Int,
        excluding excludedURLs: Set<String> = []
    ) -> [HistoryRecord] {
        Array(
            recordsByURL.values
                .filter { !excludedURLs.contains($0.normalizedURL) }
                .sorted { $0.lastVisitedAt > $1.lastVisitedAt }
                .prefix(max(0, limit))
        )
    }
    
    /// Returns history records that match typed omnibar text.
    ///
    /// Example:
    ///     `await matching("git", limit: 8)` can return GitHub history rows.
    func matching(
        _ query: String,
        limit: Int,
        excluding excludedURLs: Set<String> = []
    ) -> [HistoryRecord] {
        Array(
            recordsByURL.values
                .filter { !excludedURLs.contains($0.normalizedURL) && $0.matches(query) }
                .sorted {
                    if $0.visitCount == $1.visitCount {
                        return $0.lastVisitedAt > $1.lastVisitedAt
                    }
                    return $0.visitCount > $1.visitCount
                }
                .prefix(max(0, limit))
        )
    }
    
    /// Deletes a history entry by its stable ID and schedules a disk write.
    public func deleteRecord(_ record: HistoryRecord) {
        guard recordsByURL.removeValue(forKey: record.id) != nil else { return }
        schedulePersist()
    }

    /// Deletes all persisted history.
    ///
    /// This is not wired to settings yet, but exists so the future privacy UI
    /// has one obvious entry point.
    func clear() {
        recordsByURL.removeAll()
        schedulePersist()
    }
}

// MARK: - Loading
extension HistoryStore {
    
    /// Applies persisted history from disk to the actor's in-memory dictionary.
    ///
    /// The JSON file stores an array for easy inspection, while the actor keeps
    /// records in a dictionary so visits can be updated by normalized URL. The
    /// actual file read happens in `loadRecords(from:)`.
    ///
    /// Example:
    ///     [
    ///         {
    ///             "normalizedURL": "https://github.com",
    ///             "title": "GitHub",
    ///             "visitCount": 3
    ///         }
    ///     ]
    ///
    /// If the file is missing, the store starts empty. If decoding fails, the
    /// store also starts empty instead of crashing the browser on launch.
    public func load() async {
        let records = await Self.loadRecords(from: fileURL)
        recordsByURL = Dictionary(
            uniqueKeysWithValues: records.map { ($0.normalizedURL, $0) }
        )
    }
    
    /// Reads persisted history from disk outside the actor executor.
    private nonisolated static func loadRecords(
        from fileURL: URL
    ) async -> [HistoryRecord] {
        await Task.detached(priority: .utility) { [fileURL] in
            guard FileManager.default.fileExists(atPath: fileURL.path) else {
                return []
            }

            do {
                let data = try Data(contentsOf: fileURL)
                return try JSONDecoder().decode([HistoryRecord].self, from: data)
            } catch {
                return []
            }
        }.value
    }
}

// MARK: - Persistance
extension HistoryStore {
    /// Schedules a debounced write of the current history snapshot.
    ///
    /// Each mutation cancels the previous pending write and schedules a new
    /// one. That means quick sequences of page loads or title updates collapse
    /// into one disk write. The scheduled task captures plain values before it
    /// leaves actor isolation, so it never reads `self` from the detached task.
    ///
    /// Example:
    ///     await recordVisit(url: githubURL, title: "GitHub")
    ///     -> updates `recordsByURL`
    ///     -> `schedulePersist()` writes SearchHistory.json after a short delay
    private func schedulePersist() {
        persistGeneration += 1
        let generation = persistGeneration
        pendingPersistTask?.cancel()

        pendingPersistTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            await self?.persistIfCurrent(generation: generation)
        }
    }

    private func persistIfCurrent(generation: Int) async {
        guard generation == persistGeneration else { return }
        await persistenceWriter.write(
            records: sortedRecordsForPersistence(),
            to: fileURL
        )
    }
}

// MARK: - Helpers
extension HistoryStore {

    /// Sorts records into the order used by the persisted JSON file.
    ///
    /// Example:
    ///     The most recently visited page is written first.
    private func sortedRecordsForPersistence() -> [HistoryRecord] {
        recordsByURL.values.sorted {
            $0.lastVisitedAt > $1.lastVisitedAt
        }
    }

    /// Filters URLs that should never become omnibar suggestions.
    ///
    /// Example:
    ///     about:blank is skipped, but https://example.com is recorded.
    static func shouldRecord(
        _ url: URL
    ) -> Bool {
        guard let scheme = url.scheme?.lowercased() else { return false }
        guard scheme == "http" || scheme == "https" else { return false }
        guard url.host(percentEncoded: false) != nil else { return false }
        return true
    }

    /// Returns the JSON file location used for history persistence.
    ///
    /// Example:
    ///     ~/Library/Application Support/com.aryanrogye.ComfyBrowserMacOS/SearchHistory.json
    static func defaultHistoryFileURL(
        fileManager: FileManager = .default,
        folderName: String,
    ) -> URL {
        let appSupport = fileManager.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? fileManager.temporaryDirectory

        return appSupport
            .appending(path: folderName, directoryHint: .isDirectory)
            .appending(path: "SearchHistory.json", directoryHint: .notDirectory)
    }

}

/// Serializes history writes so an older debounced snapshot cannot overwrite a
/// newer one that has already been queued.
private actor HistoryPersistenceWriter {
    func write(records: [HistoryRecord], to fileURL: URL) {
        do {
            let directory = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
            
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(records)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            return
        }
    }
}
