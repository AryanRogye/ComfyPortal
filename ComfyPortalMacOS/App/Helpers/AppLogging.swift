//
//  AppLogging.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/14/26.
//

import OSLog
import Defaults
import LoggingCore

enum AppLogging {

    public final class Key {
        let category: String
        private let logger: Logger

        public init(_ category: String) {
            self.category = category

            self.logger = Logger(
                subsystem: subsystem,
                category: category
            )
        }

        func log(_ message: String) {
            write(message, level: .notice)
        }

        let showMessagesInConsole = false

        func debug(_ message: String) { write(message, level: .debug) }
        func info(_ message: String) { write(message, level: .info) }
        func error(_ message: String) { write(message, level: .error) }
        func fault(_ message: String) { write(message, level: .fault) }

        private func write(_ message: String, level: LogEntry.Level) {
            let osLevel: OSLogType = switch level {
            case .debug: .debug
            case .info: .info
            case .notice: .default
            case .error: .error
            case .fault: .fault
            }
            logger.log(level: osLevel, "\(message, privacy: .private)")
            guard Defaults[.enableAppLogging] else { return }
            LoggingCore.shared.log(message, category: category, level: level)
            if showMessagesInConsole {
                print("Message: \(message)")
            }
        }

    }

    /**
     log stream --level info \
     --predicate 'subsystem == "com.aryanrogye.ComfyPortalMacOS"'
     */
    static let subsystem = "com.aryanrogye.ComfyPortalMacOS"
}

extension AppLogging {
    static subscript(_ key: Key) -> Key {
        return key
    }
}

extension AppLogging.Key {
    static let startup = AppLogging.Key("Startup")
    static let networkFiltering = AppLogging.Key("NetworkFiltering")
    static let webModel = AppLogging.Key("WebModel")
    static let navigation = AppLogging.Key("Navigation")
    static let lifecycle = AppLogging.Key("Lifecycle")
    static let windowBehavior = AppLogging.Key("WindowBehavior")
    static let tabBehavior = AppLogging.Key("TabBehavior")
    static let passkeys = AppLogging.Key("Passkeys")
}
