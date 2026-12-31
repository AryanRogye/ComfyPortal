import Defaults
import Foundation
import Testing
@testable import ComfyPortal

/// Checks logins that ask for the email on one screen and the password on the next.
@Suite(.serialized)
@MainActor
struct PasswordManagerTests {
    /// `.invalid` is never a real website, so nothing can be saved for it.
    private let host = "login.comfyportal.invalid"

    /// Turns the password manager on for the test, then puts the user's own setting back.
    private func withPasswordManager(_ test: (PasswordManager) -> Void) {
        let previous = Defaults[.enablePasswordManager]
        defer { Defaults[.enablePasswordManager] = previous }
        let manager = PasswordManager()
        manager.enablePasswordManager = true
        test(manager)
    }

    @Test func emailFromFirstScreenIsSavedWithPassword() {
        withPasswordManager { manager in
            let tab = UUID()
            manager.rememberUsername("me@example.com", host: host, webViewID: tab)
            manager.showSavePasswordPrompt(host, nil, "secret", webViewID: tab)
            #expect(manager.passwordPrompt?.username == "me@example.com")

            /// A second try after a wrong password still knows the email.
            manager.showSavePasswordPrompt(host, nil, "secret2", webViewID: tab)
            #expect(manager.passwordPrompt?.username == "me@example.com")
        }
    }

    @Test func emailIsNotUsedForAnotherSiteOrTab() {
        withPasswordManager { manager in
            let tab = UUID()
            manager.rememberUsername("me@example.com", host: "other.invalid", webViewID: tab)
            manager.showSavePasswordPrompt(host, nil, "secret", webViewID: tab)
            #expect(manager.passwordPrompt != nil)
            #expect(manager.passwordPrompt?.username == nil)

            manager.rememberUsername("me@example.com", host: host, webViewID: tab)
            manager.showSavePasswordPrompt(host, nil, "secret", webViewID: UUID())
            #expect(manager.passwordPrompt?.username == nil)
        }
    }

    @Test func usernameOnThePasswordScreenWins() {
        withPasswordManager { manager in
            let tab = UUID()
            manager.rememberUsername("old@example.com", host: host, webViewID: tab)
            manager.showSavePasswordPrompt(host, "new@example.com", "secret", webViewID: tab)
            #expect(manager.passwordPrompt?.username == "new@example.com")
        }
    }

    @Test func turningOffPasswordManagerForgetsTheEmail() {
        withPasswordManager { manager in
            let tab = UUID()
            manager.rememberUsername("me@example.com", host: host, webViewID: tab)
            manager.enablePasswordManager = false
            manager.enablePasswordManager = true
            manager.showSavePasswordPrompt(host, nil, "secret", webViewID: tab)
            #expect(manager.passwordPrompt != nil)
            #expect(manager.passwordPrompt?.username == nil)
        }
    }
}
