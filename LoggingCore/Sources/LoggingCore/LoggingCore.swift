import Foundation
import AppKit
import Observation

public struct LogEntry: Identifiable, Sendable, Equatable, Codable {
    public enum Level: String, Sendable, Codable {
        case debug, info, notice, error, fault
    }

    public let id: UUID
    public let date: Date
    public let category: String
    public let level: Level
    public let message: String

    public init(
        id: UUID = UUID(),
        date: Date,
        category: String,
        level: Level,
        message: String
    ) {
        self.id = id
        self.date = date
        self.category = category
        self.level = level
        self.message = message
    }
}

@Observable
@MainActor
public final class LoggingCore {
    public static let shared = LoggingCore()

    public private(set) var logs: [LogEntry] = []
    public private(set) var userLogs: [Date: [LogEntry]] = [:]

    private let logQueue = DispatchQueue(
        label: "com.comfyportal.logging",
        qos: .utility
    )

    /// Logs live next to notes in Application Support/ComfyPortal instead of
    /// ~/Library/Logs, because Mac cleaners (Mole, CleanMyMac, ...) wipe ~/Library/Logs
    /// but leave app data alone.
    ///
    /// Example: ~/Library/Application Support/ComfyPortal/Logs
    public let logsURL: URL

    nonisolated var style: Date.ISO8601FormatStyle {
        /// Use the local time zone so a log file rolls over at local midnight, not UTC midnight.
        Date.ISO8601FormatStyle(timeZone: .current).year().month().day().dateSeparator(.dash)
    }

    public var logFileName: String {
        "ComfyPortal-\(Date.now.formatted(style)).log"
    }

    public convenience init() {
        self.init(logsURL: URL.applicationSupportDirectory
            .appending(path: "ComfyPortal", directoryHint: .isDirectory)
            .appending(path: "Logs", directoryHint: .isDirectory))
    }

    init(logsURL: URL) {
        self.logsURL = logsURL
        /// create logsURL
        do {
            try FileManager.default.createDirectory(at: logsURL, withIntermediateDirectories: true)
        } catch {
            print("Cant Create Logs Folder: \(error.localizedDescription)")
        }
        loadLogs()
    }

    public func loadLogs() {
        // Use the writer queue so a reload cannot read a partial entry or overwrite a newer one.
        logQueue.async { [weak self, logsURL] in
            guard let self,
                  let files = try? FileManager.default.contentsOfDirectory(
                    at: logsURL, includingPropertiesForKeys: nil, options: .skipsHiddenFiles
                  ) else { return }
            var logs: [Date: [LogEntry]] = [:]
            for file in files {
                guard let data = try? Data(contentsOf: file) else {
                    continue
                }
                guard let items = try? decodeConcatenated(LogEntry.self, from: data) else {
                    continue
                }
                guard let date = logDate(from: file.lastPathComponent) else {
                    continue
                }
                logs[date] = items
            }

            let snapshot = logs
            DispatchQueue.main.async {
                self.userLogs = snapshot
            }
        }
    }

    public func log(_ message: String, category: String, level: LogEntry.Level = .notice, date: Date = .now) {
        /// Create File
        let file = logsURL.appendingPathComponent(logFileName, isDirectory: false)
        let day = logDate(from: file.lastPathComponent)

        /// Create Entry To Append to logs
        let entry = LogEntry(date: date, category: category, level: level, message: message)

        /// Encode to Json
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard var data = try? encoder.encode(entry) else {
            print("Error Creating Json")
            return
        }
        data.append(contentsOf: "\n".utf8)

        let json = data

        logQueue.async { [weak self] in
            if !FileManager.default.fileExists(atPath: file.path) {
                FileManager.default.createFile(
                    atPath: file.path,
                    contents: nil
                )
            }

            do {
                let handle = try FileHandle(forWritingTo: file)
                defer { try? handle.close() }

                try handle.seekToEnd()
                try handle.write(contentsOf: json)
                if let day {
                    DispatchQueue.main.async {
                        self?.userLogs[day, default: []].append(entry)
                    }
                }
            } catch {
                print("Error Getting Handle: \(error.localizedDescription)")
            }
        }
    }

    public func clear() {
        logs.removeAll()
    }
}

extension LoggingCore {

    nonisolated func logDate(from filename: String) -> Date? {
        guard let match = filename.firstMatch(of: /^ComfyPortal-(\d{4}-\d{2}-\d{2})\.log$/) else {
            return nil
        }
        return try? Date(String(match.1), strategy: style)
    }

    nonisolated func decodeConcatenated<T: Decodable>(_ type: T.Type, from data: Data) throws -> [T] {
        let decoder = JSONDecoder()
        let bytes = [UInt8](data)
        var results: [T] = []
        var depth = 0
        var start = 0
        var inString = false
        var escaped = false

        for (i, b) in bytes.enumerated() {
            if inString {
                if escaped { escaped = false }
                else if b == UInt8(ascii: "\\") { escaped = true }
                else if b == UInt8(ascii: "\"") { inString = false }
                continue
            }
            switch b {
            case UInt8(ascii: "\""):
                inString = true
            case UInt8(ascii: "{"):
                if depth == 0 { start = i }
                depth += 1
            case UInt8(ascii: "}"):
                depth -= 1
                if depth == 0 {
                    results.append(try decoder.decode(T.self, from: Data(bytes[start...i])))
                }
            default:
                break
            }
        }
        return results
    }
}
