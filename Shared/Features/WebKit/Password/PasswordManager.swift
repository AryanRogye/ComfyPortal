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
import Defaults

@Observable
@MainActor
final class PasswordManager {

    var passwordPrompt: UserWebsitePassword?
    var fillSuggestion: PasswordFillSuggestion?

    var enablePasswordManager: Bool = Defaults[.enablePasswordManager] {
        didSet {
            Defaults[.enablePasswordManager] = enablePasswordManager

            if !enablePasswordManager {
                passwordPrompt = nil
                fillSuggestion = nil
                filledCredentials.removeAll()
            }
        }
    }

    @ObservationIgnored private var filledCredentials: [UUID: UserWebsitePassword] = [:]
    @ObservationIgnored private let passwordKeychain = PasswordKeychainManager()

    func handleFocus(_ payload: [String: Any], host: String, webViewID: UUID) {
        guard enablePasswordManager else { return }
        guard payload["action"] as? String == "login",
              let fieldID = payload["fieldID"] as? String,
              let passwordFieldIDs = payload["passwordFieldIDs"] as? [String],
              let rect = Self.fieldRect(from: payload["rect"]) else {
            dismissFillSuggestion(for: webViewID)
            return
        }

        let credentials = passwordKeychain.loadCredentials(host: host)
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
        guard enablePasswordManager else { return }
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
        guard enablePasswordManager else { return }
        guard fillSuggestion?.webViewID == webViewID,
              payload["fieldID"] as? String == fillSuggestion?.fieldID,
              let rect = Self.fieldRect(from: payload["rect"]) else { return }
        fillSuggestion?.rect = rect
    }

    func fill(_ credential: UserWebsitePassword, from suggestion: PasswordFillSuggestion, in webView: WKWebView) async {
        guard enablePasswordManager else { return }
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

    public func dismissFillSuggestion(for webViewID: UUID) {
        if fillSuggestion?.webViewID == webViewID {
            fillSuggestion = nil
        }
    }

    // MARK: - UI Related
    public func showSavePasswordPrompt(
        _ host: String,
        _ username: String?,
        _ password: String,
        webViewID: UUID
    ) {
        guard enablePasswordManager else { return }
        func resolveUsername() -> String? {
            var resolvedUsername = username
            if resolvedUsername?.isEmpty == true {
                resolvedUsername = nil
            }
            if resolvedUsername == nil {
                if let filledCredential,
                   filledCredential.host == host,
                   filledCredential.protectedPassword == password {
                    resolvedUsername = filledCredential.username
                }
            }
            return resolvedUsername
        }

        func alreadySaved() -> Bool {
            let savedCredentials = passwordKeychain.loadCredentials(host: host)
            let alreadySaved = savedCredentials.contains { credential in
                let savedUsername = credential.username ?? ""

                return savedUsername == account &&
                credential.protectedPassword == password
            }
            return alreadySaved
        }

        /// remove the webID in which its saved to
        let filledCredential = filledCredentials.removeValue(forKey: webViewID)
        let resolvedUsername = resolveUsername()

        let account = resolvedUsername ?? ""
        guard !alreadySaved() else { return }

        withAnimation(.spring) {
            passwordPrompt = .init(
                host: host,
                username: resolvedUsername,
                protectedPassword: password
            )
        }
    }

    // MARK: - Keychain Related
    @discardableResult
    public func savePassword() -> OSStatus {
        return passwordKeychain.savePassword(&passwordPrompt)
    }

    public func loadAllCredentials() -> [UserWebsitePassword] {
        passwordKeychain.loadCredentials(host: nil)
    }

    @discardableResult
    public func delete(host: String, account: String) -> OSStatus {
        return passwordKeychain.delete(host: host, account: account)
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


