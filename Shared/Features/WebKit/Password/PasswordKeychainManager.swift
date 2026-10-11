//
//  PasswordKeychainManager.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/11/26.
//

import Foundation
import Security

final class PasswordKeychainManager {

    private static let servicePrefix = "com.aryanrogye.ComfyPortalMacOS.website-password."
    private static let ownershipTag = Data("com.aryanrogye.ComfyPortalMacOS.website-password".utf8)

    public func savePassword(
        _ password: inout UserWebsitePassword?
    ) -> OSStatus {
        guard let pass = password else {
            return errSecParam
        }
        let account = pass.username ?? ""
        let passwordData = Data(pass.protectedPassword.utf8)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.servicePrefix + pass.host,
            kSecAttrGeneric as String: Self.ownershipTag,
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
            password = nil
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
            password = nil
        }

        return addStatus
    }

    public func delete(host: String, account: String) -> OSStatus {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.servicePrefix + host,
            kSecAttrGeneric as String: Self.ownershipTag,
            kSecAttrAccount as String: account
        ]
        return SecItemDelete(query as CFDictionary)
    }

    public func loadCredentials(host: String?) -> [UserWebsitePassword] {
        // Enumerate references first: password data must be read one item at a time.
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrGeneric as String: Self.ownershipTag,
            kSecMatchLimit as String: kSecMatchLimitAll,
            kSecReturnAttributes as String: true,
            kSecReturnPersistentRef as String: true
        ]
        if let host {
            query[kSecAttrService as String] = Self.servicePrefix + host
        }

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess,
              let items = result as? [[String: Any]] else {
            if status != errSecItemNotFound {
                print("Keychain credential enumeration failed:", status)
            }
            return []
        }

        return items.compactMap { item in
            guard let reference = item[kSecValuePersistentRef as String] as? Data,
                  let service = item[kSecAttrService as String] as? String,
                  service.hasPrefix(Self.servicePrefix) else {
                return nil
            }
            let passwordQuery: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrGeneric as String: Self.ownershipTag,
                kSecValuePersistentRef as String: reference,
                kSecMatchLimit as String: kSecMatchLimitOne,
                kSecReturnData as String: true
            ]
            var passwordResult: CFTypeRef?
            let passwordStatus = SecItemCopyMatching(passwordQuery as CFDictionary, &passwordResult)
            guard passwordStatus == errSecSuccess,
                  let data = passwordResult as? Data,
                  let password = String(data: data, encoding: .utf8) else {
                print("Keychain credential read failed:", passwordStatus)
                return nil
            }
            return UserWebsitePassword(
                host: String(service.dropFirst(Self.servicePrefix.count)),
                username: item[kSecAttrAccount as String] as? String,
                protectedPassword: password
            )
        }
    }
}
