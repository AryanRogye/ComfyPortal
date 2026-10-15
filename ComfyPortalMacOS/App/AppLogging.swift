//
//  AppLogging.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/14/26.
//

import OSLog

enum AppLogging {

    public final class Key {
        let category: String
        let log: Logger

        public init(_ category: String) {
            self.category = category

            self.log = Logger(
                subsystem: subsystem,
                category: category
            )
        }
    }

    /**
     log stream --level info \
     --predicate 'subsystem == "com.aryanrogye.ComfyPortalMacOS"'
     */
    static let subsystem = "com.aryanrogye.ComfyPortalMacOS"
}

extension AppLogging {
    static subscript(_ key: Key) -> Logger {
        return key.log
    }
}

extension AppLogging.Key {
    static let startup = AppLogging.Key("Startup")
    static let networkFiltering = AppLogging.Key("NetworkFiltering")
    static let webModel = AppLogging.Key("WebModel")
}
