//
//  PasswordManager.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import Foundation
import SwiftUI
import Security
import WebKit

@Observable
@MainActor
final class PasswordManager {

    private static let servicePrefix = "com.aryanrogye.ComfyPortalMacOS.website-password."
    private static let ownershipTag = Data("com.aryanrogye.ComfyPortalMacOS.website-password".utf8)

    var passwordPrompt: UserWebsitePassword?
    var fillSuggestion: PasswordFillSuggestion?
    @ObservationIgnored private var filledCredentials: [UUID: UserWebsitePassword] = [:]

    func handleFocus(_ payload: [String: Any], host: String, webViewID: UUID) {
        guard payload["action"] as? String == "login",
              let fieldID = payload["fieldID"] as? String,
              let passwordFieldIDs = payload["passwordFieldIDs"] as? [String],
              let rect = Self.fieldRect(from: payload["rect"]) else {
            dismissFillSuggestion(for: webViewID)
            return
        }

        let credentials = loadCredentials(host: host)
        guard !credentials.isEmpty, !passwordFieldIDs.isEmpty else {
            dismissFillSuggestion(for: webViewID)
            return
        }
        fillSuggestion = PasswordFillSuggestion(
            webViewID: webViewID,
            host: host,
            fieldID: fieldID,
            usernameFieldID: payload["usernameFieldID"] as? String,
            passwordFieldIDs: passwordFieldIDs,
            rect: rect,
            credentials: credentials
        )
    }

    func handleBlur(_ payload: [String: Any], webViewID: UUID) {
        guard let suggestion = fillSuggestion,
              suggestion.webViewID == webViewID,
              payload["fieldID"] as? String == suggestion.fieldID else { return }

        // The native picker takes focus before its button action fires.
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            if fillSuggestion?.id == suggestion.id {
                fillSuggestion = nil
            }
        }
    }

    func updateFieldRect(_ payload: [String: Any], webViewID: UUID) {
        guard fillSuggestion?.webViewID == webViewID,
              payload["fieldID"] as? String == fillSuggestion?.fieldID,
              let rect = Self.fieldRect(from: payload["rect"]) else { return }
        fillSuggestion?.rect = rect
    }

    func fill(_ credential: UserWebsitePassword, from suggestion: PasswordFillSuggestion, in webView: WKWebView) async {
        defer {
            if fillSuggestion?.id == suggestion.id {
                fillSuggestion = nil
            }
        }
        guard fillSuggestion?.id == suggestion.id,
              webView.url?.scheme == "https",
              webView.url?.host == suggestion.host,
              credential.host == suggestion.host else { return }

        let request: [String: Any] = [
            "usernameFieldID": suggestion.usernameFieldID ?? "",
            "passwordFieldIDs": suggestion.passwordFieldIDs,
            "username": credential.username ?? "",
            "password": credential.protectedPassword
        ]

        do {
            _ = try await webView.callAsyncJavaScript(
                "window.__comfyPasswordManager?.fillCredentials(request)",
                arguments: ["request": request],
                in: nil,
                contentWorld: WKContentWorld.world(name: "ComfyPortalPasswordManager")
            )
            filledCredentials[suggestion.webViewID] = credential
        } catch {
            print("Password fill failed:", error)
        }
    }

    private static func fieldRect(from value: Any?) -> CGRect? {
        guard let values = value as? [String: Double],
              let x = values["x"], let y = values["y"],
              let width = values["width"], let height = values["height"] else { return nil }
        return CGRect(x: x, y: y, width: width, height: height)
    }

    func dismissFillSuggestion(for webViewID: UUID) {
        if fillSuggestion?.webViewID == webViewID {
            fillSuggestion = nil
        }
    }

    public func showSavePasswordPrompt(
        _ host: String,
        _ username: String?,
        _ password: String,
        webViewID: UUID
    ) {
        let filledCredential = filledCredentials.removeValue(forKey: webViewID)
        let submittedUsername = username.flatMap { $0.isEmpty ? nil : $0 }
        let resolvedUsername = submittedUsername ?? (
            filledCredential?.host == host && filledCredential?.protectedPassword == password
                ? filledCredential?.username : nil
        )
        let account = resolvedUsername ?? ""
        let alreadySaved = loadCredentials(host: host).contains {
            ($0.username ?? "") == account && $0.protectedPassword == password
        }
        guard !alreadySaved else { return }

        withAnimation(.spring) {
            passwordPrompt = .init(
                host: host,
                username: resolvedUsername,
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
            kSecAttrService as String: Self.servicePrefix + password.host,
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

    func loadAllCredentials() -> [UserWebsitePassword] {
        loadCredentials(host: nil)
    }

    private func loadCredentials(host: String?) -> [UserWebsitePassword] {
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

    @discardableResult
    public func delete(host: String, account: String) -> OSStatus {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.servicePrefix + host,
            kSecAttrGeneric as String: Self.ownershipTag,
            kSecAttrAccount as String: account
        ]
        return SecItemDelete(query as CFDictionary)
    }

    func loadAll(host: String) -> [(account: String, passwordData: Data)] {
        loadCredentials(host: host).map {
            (account: $0.username ?? "", passwordData: Data($0.protectedPassword.utf8))
        }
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

struct UserWebsitePassword: Hashable {
    public var host: String
    public var username: String?
    public var protectedPassword: String

    init(host: String, username: String?, protectedPassword: String) {
        self.host = host
        self.username = username
        self.protectedPassword = protectedPassword
    }
}

struct PasswordFillSuggestion {
    let id = UUID()
    let webViewID: UUID
    let host: String
    let fieldID: String
    let usernameFieldID: String?
    let passwordFieldIDs: [String]
    var rect: CGRect
    let credentials: [UserWebsitePassword]
}
