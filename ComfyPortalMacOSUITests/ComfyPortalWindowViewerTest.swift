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

    func testReverseTabSwitcherMovesBackOneTabWhenBacktickRepeats() async throws {
        let app = makeApplication()
        app.launchEnvironment["UI_TESTING"] = "1"
        app.launch()

        _ = getNewTabButton(in: app, clickCount: 19)
        let tabs = app.descendants(matching: .any).matching(identifier: "browser.tab")
        XCTAssertEqual(tabs.count, 20)
        let firstID = try XCTUnwrap(tabs.element(boundBy: 17).value as? String)
        let secondID = try XCTUnwrap(tabs.element(boundBy: 19).value as? String)
        let lastID = try XCTUnwrap(tabs.element(boundBy: 10).value as? String)

        // Commit a switch first so the next session uses the updated tab order.
        try await triggerTabSwitcher(count: 2, andWaitFor: 0) {}
        let firstSelection = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "selected == true"), object: tabs.element(boundBy: 17)
        )
        await fulfillment(of: [firstSelection], timeout: 8)

        try await triggerTabSwitcher(count: 1, andWaitFor: 0) {
            let switcher = app.descendants(matching: .any)["tabSwitcher"]
            XCTAssertTrue(switcher.waitForExistence(timeout: 8))
            let cards = switcher.descendants(matching: .any)
            let secondCard = cards["tabSwitcher.tab.\(secondID)"]
            let forwardSelected = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "selected == true"), object: secondCard
            )
            await self.fulfillment(of: [forwardSelected], timeout: 8)

            let source = CGEventSource(stateID: .combinedSessionState)
            let down = CGEvent.event(keyboardEventSource: source, key: .backtick, keyDown: true)
            down?.flags = .maskControl
            down.tap()

            let repeatedDown = CGEvent.event(keyboardEventSource: source, key: .backtick, keyDown: true)
            repeatedDown?.flags = .maskControl
            repeatedDown?.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
            repeatedDown.tap()

            let up = CGEvent.event(keyboardEventSource: source, key: .backtick, keyDown: false)
            up?.flags = .maskControl
            up.tap()

            let firstCard = cards["tabSwitcher.tab.\(firstID)"]
            let firstHighlighted = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "selected == true"), object: firstCard
            )
            await self.fulfillment(of: [firstHighlighted], timeout: 8)

            // A separate press wraps from the first card to the last.
            down.tap()
            up.tap()
        }

        let expectedTab = tabs.matching(NSPredicate(format: "value == %@", lastID)).firstMatch
        let expectedActive = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "selected == true"), object: expectedTab
        )
        await fulfillment(of: [expectedActive], timeout: 8)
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
