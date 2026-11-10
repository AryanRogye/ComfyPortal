import Foundation
import Observation

public struct LogEntry: Identifiable, Sendable, Equatable {
    public enum Level: String, Sendable {
        case debug, info, notice, error, fault
    }

    public let id = UUID()
    public let date: Date
    public let category: String
    public let level: Level
    public let message: String
}

@Observable
@MainActor
public final class LoggingCore {
    public static let shared = LoggingCore()

    public private(set) var logs: [LogEntry] = []
    public let capacity: Int

    public init(capacity: Int = 2_000) {
        precondition(capacity > 0)
        self.capacity = capacity
    }

    public func log(_ message: String, category: String, level: LogEntry.Level = .notice, date: Date = .now) {
        logs.append(LogEntry(date: date, category: category, level: level, message: message))
        if logs.count > capacity {
            logs.removeFirst(logs.count - capacity)
        }
    }

    public func clear() {
        logs.removeAll()
    }
}
