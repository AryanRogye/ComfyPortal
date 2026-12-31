import Foundation
import Security

enum MicrosoftSessionKeychain {
    private static let service = "com.aryanrogye.ComfyPortal.microsoft-session"
    private static let installationKey = "microsoftSessionInstallationID"

    /// Builds the lookup for our saved Microsoft sign-in.
    /// kSecUseDataProtectionKeychain picks the newer keychain, which trusts the app
    /// by its signing. The old login keychain asks for your Mac password instead.
    private static func query() throws -> [String: Any] {
        let defaults = UserDefaults.standard
        let installationID: String
        if let existing = defaults.string(forKey: installationKey) {
            installationID = existing
        } else {
            // Keychain items can survive uninstall. Never restore a previous
            // installation's sign-in into a newly installed app.
            let status = SecItemDelete([kSecClass: kSecClassGenericPassword,
                                       kSecUseDataProtectionKeychain: true,
                                       kSecAttrService: service] as CFDictionary)
            try check(status, allowingNotFound: true)
            installationID = UUID().uuidString
            defaults.set(installationID, forKey: installationKey)
        }
        return [kSecClass as String: kSecClassGenericPassword,
                kSecUseDataProtectionKeychain as String: true,
                kSecAttrService as String: service,
                kSecAttrAccount as String: installationID]
    }

    static func read() throws -> Data? {
        var query = try query()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        try check(status, allowingNotFound: true)
        return result as? Data
    }

    static func write(_ data: Data?) throws {
        let query = try query()
        guard let data else {
            try check(SecItemDelete(query as CFDictionary), allowingNotFound: true)
            return
        }
        let values: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let status = SecItemUpdate(query as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            try check(SecItemAdd(query.merging(values) { _, new in new } as CFDictionary, nil))
        } else {
            try check(status)
        }
    }

    private static func check(_ status: OSStatus, allowingNotFound: Bool = false) throws {
        guard status != errSecSuccess,
              !(allowingNotFound && status == errSecItemNotFound) else { return }
        throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
    }
}
