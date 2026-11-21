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
    private let decodeQueue = DispatchQueue(
        label: "com.comfyportal.decode.logging",
        qos: .utility
    )

    private var bundleID: String? {
        Bundle.main.bundleIdentifier
    }
    private var baseLogs: URL? {
        return FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("Logs", isDirectory: true)
    }
    public var logsURL: URL? {
        guard let bundleID else { return nil }
        return baseLogs?
            .appendingPathComponent(bundleID, isDirectory: true)
    }

    nonisolated var style: Date.ISO8601FormatStyle {
        /// Use the local time zone so a log file rolls over at local midnight, not UTC midnight.
        Date.ISO8601FormatStyle(timeZone: .current).year().month().day().dateSeparator(.dash)
    }

    public var logFileName: String {
        "ComfyPortal-\(Date.now.formatted(style)).log"
    }

    public init() {
        guard let logsURL else {
            print("Cant Log ComfyPortal Due To: BundleID: \(bundleID ?? "NIL") Library/Logs: \(baseLogs?.path ?? "NIL")")
            return
        }
        /// create logsURL
        do {
            try FileManager.default.createDirectory(at: logsURL, withIntermediateDirectories: true)
        } catch {
            print("Cant Create Logs Folder: \(error.localizedDescription)")
        }
        loadLogs()
    }

    public func loadLogs() {
        guard let folder = logsURL else { return }
        let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
        guard let files else { return }

        decodeQueue.async { [weak self] in
            guard let self else { return }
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

            Task { @MainActor in
                userLogs = logs
            }
        }
    }

    public func log(_ message: String, category: String, level: LogEntry.Level = .notice, date: Date = .now) {
        /// Create File
        guard let file = logsURL?.appendingPathComponent(logFileName, isDirectory: false) else { return }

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

        logQueue.async {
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
