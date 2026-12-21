import Foundation
import Testing
import Defaults
@testable import ComfyPortal

@Suite(.serialized)
@MainActor
struct TabExpirationTests {
    @Test(arguments: [
        (TabExpirationTime.never, 0.0), (.oneHour, 3_600.0),
        (.threeHours, 10_800.0), (.sixHours, 21_600.0),
        (.twelveHours, 43_200.0), (.oneDay, 86_400.0)
    ])
    func expirationDurations(time: TabExpirationTime, seconds: Double) {
        #expect(Double(time.seconds) == seconds)
    }

    @Test func `Switching and background creation track inactivity`() async throws {
        let oldTesting = getenv("UI_TESTING").map { String(cString: $0) }
        setenv("UI_TESTING", "1", 1)
        defer {
            if let oldTesting { setenv("UI_TESTING", oldTesting, 1) }
            else { unsetenv("UI_TESTING") }
        }
        let manager = TabManager()
        defer { manager.tabExpiration.stop() }
        let first = try #require(manager.activeTab)
        try await Task.sleep(for: .milliseconds(150))
        let background = try #require(manager.addTab(switchTo: false))
        #expect(background.lastActiveAt != nil)
        #expect(first.lastActiveAt == nil)

        let tab = try #require(manager.tabs.first { $0.id == background.id })
        manager.switchTo(tab: tab)
        #expect(first.lastActiveAt != nil)
        #expect(background.lastActiveAt == nil)

        // The close callback must preserve the active tab and the last regular tab.
        manager.tabExpiration.onCloseTab?(tab)
        #expect(manager.tabs.count == 2)
        let inactive = try #require(manager.tabs.first { $0.id == first.id })
        manager.tabExpiration.onCloseTab?(inactive)
        #expect(manager.tabs.count == 1)
        manager.tabExpiration.onCloseTab?(tab)
        #expect(manager.tabs.count == 1)
    }

    @Test func `Expiration closes only overdue tabs and can be disabled`() async throws {
        let previous = Defaults[.tabExpirationTime]
        defer { Defaults[.tabExpirationTime] = previous }
        Defaults[.tabExpirationTime] = .never
        let manager = TabExpirationManager(waitTime: 0.05)
        defer { manager.stop() }
        let services = WebViewModelServices(
            networkFilteringService: NetworkFilteringService(),
            popupFilteringService: PopupFilteringService(),
            searchCoordinator: SearchCoordinator()
        )
        let profile = BrowserProfile(id: UUID(), name: "Default", isDefault: true)
        let overdue = RegularTab(vm: WebViewModel(isPrivate: false, services: services, profile: profile))
        let recent = RegularTab(vm: WebViewModel(isPrivate: false, services: services, profile: profile))
        let active = RegularTab(vm: WebViewModel(isPrivate: false, services: services, profile: profile))
        overdue.webViewModel.lastActiveAt = Date().addingTimeInterval(-3_601)
        recent.webViewModel.lastActiveAt = .now
        var closed: [WebViewModel.ID] = []
        manager.assignClosures(onGetTabs: { [overdue, recent, active] }, onCloseTab: { closed.append($0.id) })
        manager.tabExpirationTime = .oneHour
        for _ in 0..<100 where closed.isEmpty {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(closed == [overdue.id])
        manager.tabExpirationTime = .never
        #expect(manager.expirationTask == nil)
    }
}
