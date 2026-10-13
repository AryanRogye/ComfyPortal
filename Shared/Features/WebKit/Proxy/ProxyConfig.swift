//
//  ProxyConfig.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/13/26.
//

import Defaults
import Foundation

struct ProxyConfig: Codable, Defaults.Serializable, Equatable {
    var ip: String
    var port: String

    var isValid: Bool {
        !ip.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        (UInt16(port).map { $0 > 0 } ?? false)
    }
}
