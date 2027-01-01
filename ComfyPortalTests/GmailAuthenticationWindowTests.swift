import Foundation
import Testing
@testable import ComfyPortal

@MainActor
struct GmailAuthenticationWindowTests {
    @Test func acceptsMailboxForAnyAccount() {
        for path in ["0/", "12/#inbox", "1/?authuser=1#sent"] {
            let url = URL(string: "https://mail.google.com/mail/u/\(path)")
            #expect(GmailAuthenticationWindow.isMailboxURL(url))
        }
    }

    @Test func rejectsSignInAndNonMailboxPages() {
        for address in [
            "https://accounts.google.com/ServiceLogin?continue=https://mail.google.com/mail/u/0/",
            "https://mail.google.com.example.org/mail/u/0/",
            "http://mail.google.com/mail/u/0/",
            "https://mail.google.com:8443/mail/u/0/",
            "https://mail.google.com/mail/u/0/logout",
            "https://mail.google.com/mail/u/abc/"
        ] {
            #expect(!GmailAuthenticationWindow.isMailboxURL(URL(string: address)))
        }
    }
}
