import Foundation
import Testing
import WebKit
@testable import ComfyPortal

@MainActor
struct MicrosoftSessionStoreTests {
    @Test func `Persistent profiles reuse only their own Microsoft session restorer`() throws {
        let firstID = UUID()
        let first = try #require(MicrosoftSessionStore.store(for: WKWebsiteDataStore(forIdentifier: firstID)))
        let same = try #require(MicrosoftSessionStore.store(for: WKWebsiteDataStore(forIdentifier: firstID)))
        let second = try #require(MicrosoftSessionStore.store(for: WKWebsiteDataStore(forIdentifier: UUID())))

        #expect(first === same)
        #expect(first !== second)
        #expect(first !== MicrosoftSessionStore.shared)
        #expect(MicrosoftSessionStore.store(for: .default()) === MicrosoftSessionStore.shared)
        #expect(MicrosoftSessionStore.store(for: .nonPersistent()) == nil)
    }

    @Test func `Keychain accounts isolate profiles and preserve the default account`() {
        let installationID = UUID().uuidString
        let firstID = UUID()
        let secondID = UUID()

        let defaultAccount = MicrosoftSessionKeychain.account(installationID: installationID, profileID: nil)
        let first = MicrosoftSessionKeychain.account(installationID: installationID, profileID: firstID)
        let second = MicrosoftSessionKeychain.account(installationID: installationID, profileID: secondID)

        #expect(defaultAccount == installationID)
        #expect(first == "\(installationID).\(firstID.uuidString)")
        #expect(second == "\(installationID).\(secondID.uuidString)")
        #expect(Set([defaultAccount, first, second]).count == 3)
    }
}
