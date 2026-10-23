//
//  ComfyPortalWindowViewerTest.swift
//  ComfyPortalMacOSUITests
//
//  Created by Aryan Rogye on 10/14/26.
//

import XCTest

final class ComfyPortalWindowViewerTest: ComfyPortalUITestCase {

    func testRemoveTabBeforeSelectedTab() async throws {
        let app = makeApplication()
        app.launchEnvironment["UI_TESTING"] = "1"
        app.launch()

        /// Switcher order: D, C, B, A.
        _ = getNewTabButton(in: app, clickCount: 3)

        /// Browser Order Becomes A,B,C,D
        let tabs = app.descendants(matching: .any).matching(identifier: "browser.tab")
        XCTAssertEqual(tabs.count, 4)


        let ids = try (0..<4).map { index in
            try XCTUnwrap(tabs.element(boundBy: index).value as? String)
        }
        XCTAssertEqual(Set(ids).count, 4, "Each browser tab must expose a unique ID")

        let bID = ids[1]
        let cID = ids[2]
        let dID = ids[3]
        let browserB = tabs.matching(NSPredicate(format: "value == %@", bID)).firstMatch
        let browserD = tabs.matching(NSPredicate(format: "value == %@", dID)).firstMatch

        /// D Will be selected
        XCTAssertFalse(browserB.isSelected)
        XCTAssertTrue(browserD.isSelected)

        try await triggerTabSwitcher(count: 2, andWaitFor: 0) {

            let switcher = app.descendants(matching: .any)["tabSwitcher"]
            XCTAssertTrue(switcher.waitForExistence(timeout: 3))
            let cards = switcher.descendants(matching: .any).matching(
                NSPredicate(format: "identifier BEGINSWITH %@", "tabSwitcher.tab.")
            )

            let bCard = cards.matching(identifier: "tabSwitcher.tab.\(bID)").firstMatch
            let cCard = cards.matching(identifier: "tabSwitcher.tab.\(cID)").firstMatch
            XCTAssertEqual(bCard.label, "Tab 3 of 4")
            XCTAssertEqual(cCard.label, "Tab 2 of 4")

            let browserC = tabs.matching(NSPredicate(format: "value == %@", cID)).firstMatch
            self.getCloseTabButton(of: browserC).click()

            let threeCards = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "count == 3"), object: cards
            )
            XCTAssertEqual(XCTWaiter.wait(for: [threeCards], timeout: 3), .completed)
            XCTAssertFalse(cCard.exists, "C must be removed from the switcher")
            XCTAssertFalse(browserC.exists, "C must be removed from the browser")

            // Closing C must preserve B's highlight as it moves from index 2 to 1.
            XCTAssertTrue(bCard.isSelected, switcher.debugDescription)
            XCTAssertEqual(bCard.label, "Tab 2 of 3")
            XCTAssertEqual(cards.matching(NSPredicate(format: "selected == true")).count, 1)
            XCTAssertTrue(browserD.isSelected, "The switcher must not commit B until Control is released")
        }

        // triggerTabSwitcher releases Control before returning.
        let bActive = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "selected == true"), object: browserB
        )
        XCTAssertEqual(XCTWaiter.wait(for: [bActive], timeout: 3), .completed)
    }

    @MainActor
    func testWindowViewer() async throws {
        let app = makeApplication()
        app.launchEnvironment["UI_TESTING"] = "1"
        app.launch()

        let button = getNewTabButton(in: app, clickCount: 4)
        let tabs = app.descendants(matching: .any).matching(identifier: "browser.tab")

        XCTAssertEqual(tabs.count, 5)
        XCTAssert(tabs.element(boundBy: 4).isSelected, "Last Tab Isnt Selected")

        try await triggerTabSwitcher(count: 1, andWaitFor: 1) {
            /// Make sure tabSwitcher is there
            let switcher = app.descendants(matching: .any)["tabSwitcher"]
            XCTAssertTrue(switcher.waitForExistence(timeout: 1))

            /// Check to make sure it has a tabSwitcher.tab.whatever
            /// the count of this is how many tabs we have
            let cards = switcher
                .descendants(matching: .any)
                .matching(NSPredicate(format: "identifier BEGINSWITH %@", "tabSwitcher.tab."))

            let fiveCards = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "count == 5"),
                object: cards
            )
            XCTAssertEqual(XCTWaiter.wait(for: [fiveCards], timeout: 3), .completed)
        }

        XCTAssert(tabs.element(boundBy: 3).isSelected, "Second To Last Tab Isnt Selected")

        /// becomes now, 3 4 2 1 0
        try await triggerTabSwitcher(count: 3, andWaitFor: 1) {}
        XCTAssert(tabs.element(boundBy: 1).isSelected, "Tab One Isnt Selected")
    }

    func triggerTabSwitcher(
        count: Int,
        andWaitFor seconds: Double,
        completionHandler: @escaping () async throws -> Void
    ) async throws {
        let source = CGEventSource(stateID: .combinedSessionState)
        let controlDown = CGEvent.event(
            keyboardEventSource: source,
            key: .controlKey,
            keyDown: true
        )
        controlDown.tap()

        defer {
            let controlUp = CGEvent.event(
                keyboardEventSource: source,
                key: .controlKey,
                keyDown: false
            )
            controlUp.tap()
        }
        for _ in 1...count {
            try await Task.sleep(nanoseconds: 500_000_000)
            let tabDown = CGEvent.event(
                keyboardEventSource: source,
                key: .tab,
                keyDown: true
            )
            tabDown?.flags = .maskControl
            tabDown.tap()

            let tabUp = CGEvent.event(
                keyboardEventSource: source,
                key: .tab,
                keyDown: false
            )
            tabUp?.flags = .maskControl
            tabUp.tap()
        }

        try await completionHandler()

        try await Task.sleep(for: .seconds(seconds))
    }

    func getCloseTabButton(
        of tab: XCUIElement
    ) -> XCUIElement {
        let button = tab.descendants(matching: .button)
            .matching(identifier: "closeTabButton")
            .firstMatch
        XCTAssertTrue(
            button.waitForExistence(timeout: 5),
            "Close button not found inside tab"
        )

        return button
    }

    func getNewTabButton(
        in app: XCUIApplication,
        clickCount: Int? = nil
    ) -> XCUIElement {
        let button = app.buttons["newTabButton"]

        XCTAssertTrue(
            button.waitForExistence(timeout: 5),
            "Button 'newTabButton' was not found"
        )

        if let clickCount {
            for _ in 0..<clickCount {
                button.click()
            }
            button.hover()
        }

        return button
    }
}
