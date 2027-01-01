import Foundation
import OSLog
import WebKit

/// A single restorer for each persistent browser store. Restoring on
/// every tab creation would resurrect cookies deleted by a later sign-out.
@MainActor
final class MicrosoftSessionStore: NSObject {
    static let shared = MicrosoftSessionStore(dataStore: .default())
    private static var profileStores: [UUID: MicrosoftSessionStore] = [:]

    /// Reuse the same restorer for every tab belonging to a persistent data store.
    static func store(for dataStore: WKWebsiteDataStore) -> MicrosoftSessionStore? {
        guard dataStore.isPersistent else { return nil }
        guard let identifier = dataStore.identifier else { return shared }

        if let store = profileStores[identifier] {
            return store
        }

        let store = MicrosoftSessionStore(dataStore: dataStore)
        profileStores[identifier] = store
        return store
    }

    private let dataStore: WKWebsiteDataStore
    private let readArchive: () throws -> Data?
    private let writeArchive: (Data?) throws -> Void
    private var restorationTask: Task<Void, Never>?
    private var clearingTask: Task<Void, Error>?
    private var restorationComplete = false
    private var snapshotGeneration = 0
    private var keychainWriteFailed = false
    private var lastWrittenSnapshot: Data?
    private var hasWrittenSnapshot = false

    var isReady: Bool { restorationComplete && clearingTask == nil }

    init(
        dataStore: WKWebsiteDataStore,
        readArchive: (@MainActor () throws -> Data?)? = nil,
        writeArchive: (@MainActor (Data?) throws -> Void)? = nil
    ) {
        self.dataStore = dataStore
        let profileID = dataStore.identifier
        self.readArchive = readArchive ?? { try MicrosoftSessionKeychain.read(profileID: profileID) }
        self.writeArchive = writeArchive ?? { try MicrosoftSessionKeychain.write($0, profileID: profileID) }
        super.init()
    }

    @MainActor deinit {
        dataStore.httpCookieStore.remove(self)
    }
}

// MARK: - Cookie Observation
extension MicrosoftSessionStore: WKHTTPCookieStoreObserver {
    func cookiesDidChange(in cookieStore: WKHTTPCookieStore) {
        Task { await saveSnapshot() }
    }
}

// MARK: - Save/Load Cookies
extension MicrosoftSessionStore {

    /// Loads Cookies before navigating
    func prepareForNavigation() async {
        await restoreIfNeeded()
        if let clearingTask { _ = await clearingTask.result }
    }

    /// Saves Cookie Snapshot into keychain
    public func saveSnapshot() async {
        guard isReady, dataStore.isPersistent, !keychainWriteFailed else { return }

        snapshotGeneration += 1
        let generation = snapshotGeneration
        let cookies = await getAllCookies()
        guard isReady, generation == snapshotGeneration else { return }

        guard let snapshot = try? MicrosoftSessionSnapshot(cookies: cookies) else { return }
        /// save into keychain the current snapshot of cookies, or if no cookies, this means we cleared it
        /// so we write nil
        do {
            let data = try snapshot.cookies.isEmpty ? nil : JSONEncoder().encode(snapshot)
            guard !hasWrittenSnapshot || data != lastWrittenSnapshot else { return }
            try writeArchive(data)
            lastWrittenSnapshot = data
            hasWrittenSnapshot = true
        } catch {
            // A denied Keychain request must not recur for every cookie change.
            keychainWriteFailed = true
            Logger(subsystem: "com.aryanrogye.ComfyPortalMacOS", category: "MicrosoftSession")
                .error("Cookie snapshot could not be saved: \(error.localizedDescription)")
        }
    }
}

// MARK: - Clear Data
extension MicrosoftSessionStore {
    public func clearAllSiteData() async throws {
        if let clearingTask {
            try await clearingTask.value
            return
        }

        /// if we're restoring just wait till we're done then clear
        if let restorationTask {
            await restorationTask.value
        }

        let task = Task {
            snapshotGeneration += 1
            try writeArchive(nil)
            await dataStore.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
        }
        clearingTask = task
        defer { clearingTask = nil }
        try await task.value
    }
}

// MARK: - Helpers
extension MicrosoftSessionStore {
    private func getAllCookies() async -> [HTTPCookie] {
        await dataStore.httpCookieStore.allCookies()
    }

    private func getCookiesFromKeychain() throws -> [HTTPCookie]? {
        /// Read the saved cookie snapshot from Keychain.
        guard let data = try readArchive() else { return nil }
        /// Decode and validate the snapshot.
        let snapshot = try JSONDecoder().decode(MicrosoftSessionSnapshot.self, from: data)
        return try snapshot.restoredCookies()
    }

    private func addMissingCookies(from cookies: [HTTPCookie] ,into existing: [HTTPCookie]) async {
        for cookie in cookies where !existing.contains(where: {
            $0.name == cookie.name && $0.domain == cookie.domain && $0.path == cookie.path
        }) {
            await dataStore.httpCookieStore.setCookie(cookie)
        }
    }

    /// makes sure the saved Microsoft session is loaded into WebKit before Outlook navigation begins.
    private func restoreIfNeeded() async {
        /// If another restore is already running, wait for that one.
        if let restorationTask {
            await restorationTask.value
            return
        }
        let task = Task {
            /// Skip restoration for private/nonpersistent browsing.
            guard dataStore.isPersistent else {
                restorationComplete = true
                return
            }
            if let cookies = try? getCookiesFromKeychain() {
                /// Get WebKit’s current cookies.
                let existing = await getAllCookies()
                /// Add only missing Microsoft cookies.
                await addMissingCookies(from: cookies, into: existing)
            }
            dataStore.httpCookieStore.add(self)
            restorationComplete = true
            await saveSnapshot()
        }
        restorationTask = task
        await task.value
    }
}
