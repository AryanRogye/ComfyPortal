//
//  PasswordManager.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import Foundation
import SwiftUI
import Security

@Observable
@MainActor
final class PasswordManager {

    var passwordPrompt: UserWebsitePassword?

    public func showSavePasswordPrompt(
        _ host: String,
        _ username: String?,
        _ password: String
    ) {
        withAnimation(.spring) {
            passwordPrompt = .init(
                host: host,
                username: username,
                protectedPassword: password
            )
        }
    }

    @discardableResult
    public func savePassword() -> OSStatus {
        guard let password = passwordPrompt else {
            return errSecParam
        }

        let account = password.username ?? ""
        let passwordData = Data(password.protectedPassword.utf8)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: password.host,
            kSecAttrAccount as String: account
        ]

        let attributes: [String: Any] = [
            kSecValueData as String: passwordData
        ]

        // Update an existing password first.
        let updateStatus = SecItemUpdate(
            query as CFDictionary,
            attributes as CFDictionary
        )

        if updateStatus == errSecSuccess {
            passwordPrompt = nil
            return errSecSuccess
        }

        // Only add a new entry if one doesn't exist.
        guard updateStatus == errSecItemNotFound else {
            return updateStatus
        }

        let newItem = query.merging(attributes) { _, new in new }

        let addStatus = SecItemAdd(
            newItem as CFDictionary,
            nil
        )

        if addStatus == errSecSuccess {
            passwordPrompt = nil
        }

        return addStatus
    }

    func loadAllCredentials() -> [(service: String, account: String, passwordData: Data)] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecMatchLimit as String: kSecMatchLimitAll,
            kSecReturnData as String: true,
            kSecReturnAttributes as String: true
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess, let items = result as? [[String: Any]] else {
            return []
        }

        var credentials: [(String, String, Data)] = []
        for item in items {
            if let service = item[kSecAttrService as String] as? String,
               let account = item[kSecAttrAccount as String] as? String,
               let data = item[kSecValueData as String] as? Data {
                credentials.append((service, account, data))
            }
        }
        return credentials
    }

    static func delete(host: String, account: String) -> OSStatus {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: host,
            kSecAttrAccount as String: account
        ]
        return SecItemDelete(query as CFDictionary)
    }

    func loadAll(host: String) -> [(account: String, passwordData: Data)] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: host,
            kSecMatchLimit as String: kSecMatchLimitAll,
            kSecReturnData as String: true,
            kSecReturnAttributes as String: true
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess, let items = result as? [[String: Any]] else {
            return []
        }

        var credentials: [(String, Data)] = []
        for item in items {
            if let account = item[kSecAttrAccount as String] as? String,
               let data = item[kSecValueData as String] as? Data {
                credentials.append((account, data))
            }
        }
        return credentials
    }
}

#if DEBUG
extension PasswordManager {
    public func createTestPasswordPrompt() {
        withAnimation(.spring) {
            self.passwordPrompt = .init(
                host: "auth.youtube.com",
                username: "someEmail@gmail.com",
                protectedPassword: "somePassword "
            )
        }
    }
}
#endif

struct UserWebsitePassword {
    public var host: String
    public var username: String?
    public var protectedPassword: String

    init(host: String, username: String?, protectedPassword: String) {
        self.host = host
        self.username = username
        self.protectedPassword = protectedPassword
    }
}
