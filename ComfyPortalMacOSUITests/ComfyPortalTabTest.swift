//
//  ComfyPortalTabTest.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/23/26.
//

import XCTest

@MainActor
final class ComfyPortalTabTest: ComfyPortalUITestCase {

    func testNewTabSearchKeepsKeyboardFocusAfterSwitchingBack() async throws {
        let app = makeApplication()
        app.launchEnvironment["UI_TESTING"] = "1"
        app.launch()
        app.activate()

        let queryField = app.textFields["newTabPageSearchField"]
        XCTAssertTrue(queryField.waitForExistence(timeout: 10))
        queryField.click()

        let tabs = app.descendants(matching: .any).matching(identifier: "browser.tab")
        let originalTab = tabs.firstMatch
        app.typeKey("t", modifierFlags: .command)
        XCTAssertTrue(tabs.element(boundBy: 1).waitForExistence(timeout: 10))
        originalTab.click()
        XCTAssertTrue(queryField.waitForExistence(timeout: 5))

        // Tab switching schedules WebKit focus half a second after selection.
        try await Task.sleep(for: .seconds(1))
        app.typeText("focus check")
        XCTAssertEqual(queryField.value as? String, "focus check")
    }

    func testDraggingAboveRegularTabReordersWithoutMovingWindow() throws {
        let app = makeApplication()
        app.launchEnvironment["UI_TESTING"] = "1"
        app.launch()
        app.activate()
        app.typeKey("t", modifierFlags: .command)

        let tabs = app.descendants(matching: .any).matching(identifier: "browser.tab")
        XCTAssertTrue(tabs.element(boundBy: 1).waitForExistence(timeout: 10))
        let ordered = tabs.allElementsBoundByIndex.sorted { $0.frame.minX < $1.frame.minX }
        let source = try XCTUnwrap(ordered.first)
        let destination = try XCTUnwrap(ordered.dropFirst().first)
        let id = try XCTUnwrap(source.value as? String)
        let window = app.windows.firstMatch
        let minimizeButton = window.buttons[XCUIIdentifierMinimizeWindow]
        XCTAssertTrue(source.frame.minY < minimizeButton.frame.midY && minimizeButton.frame.midY < source.frame.maxY,
                      "Traffic lights and tabs must share a row")
        let originalFrame = window.frame
        let start = source.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0))
            .withOffset(CGVector(dx: 0, dy: -2))
        start.click(forDuration: 0.2, thenDragTo: destination.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5)))

        XCTAssertEqual(window.frame, originalFrame)
        let reordered = tabs.allElementsBoundByIndex.sorted { $0.frame.minX < $1.frame.minX }
        XCTAssertEqual(reordered.dropFirst().first?.value as? String, id)
    }

    func testDraggingTopWindowEdgeResizesWindow() {
        let app = makeApplication()
        app.launchEnvironment["UI_TESTING"] = "1"
        app.launch()
        app.activate()

        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 10))
        let original = window.frame
        let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0))
            .withOffset(CGVector(dx: 0, dy: 1))
        start.click(forDuration: 0.2, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 48)))

        XCTAssertLessThan(window.frame.height, original.height - 20)
        XCTAssertEqual(window.frame.maxY, original.maxY, accuracy: 1)
    }

    func testDraggingEmptyTabBarMovesWindow() {
        let app = makeApplication()
        app.launchEnvironment["UI_TESTING"] = "1"
        app.launch()
        app.activate()
        let window = app.windows.firstMatch
        let addButton = app.buttons["newTabButton"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 10))
        let start = addButton.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.8))
            .withOffset(CGVector(dx: 24, dy: 0))
        let original = window.frame
        start.click(forDuration: 0.2, thenDragTo: start.withOffset(CGVector(dx: 40, dy: 35)))
        XCTAssertGreaterThan(abs(window.frame.midX - original.midX), 20)
    }

    func testPausedYouTubeFullscreenRepeatedly() async throws {
        let app = makeApplication()
        app.launchEnvironment["UI_TESTING"] = "1"
        app.launch()
        app.activate()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 15))
        let address = app.textFields.matching(NSPredicate(format: "placeholderValue CONTAINS %@", "enter address")).firstMatch
        XCTAssertTrue(address.waitForExistence(timeout: 10))
        address.click()
        address.typeKey("a", modifierFlags: .command)
        address.typeText("https://www.youtube.com/watch?v=aqz-KE-bpKQ")
        address.typeKey(.return, modifierFlags: [])

        let play = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "(?i)^Play($| \\(k\\)$| keyboard shortcut k$)")).firstMatch
        let pause = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "(?i)^Pause($| \\(k\\)$| keyboard shortcut k$)")).firstMatch
        let playerReady = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in play.exists || pause.exists },
            object: nil
        )
        let ready = XCTWaiter.wait(for: [playerReady], timeout: 45)
        if ready != .completed {
            let hierarchy = XCTAttachment(string: app.debugDescription)
            hierarchy.name = "YouTube player unavailable"
            hierarchy.lifetime = .keepAlways
            add(hierarchy)
        }
        XCTAssertEqual(ready, .completed, "YouTube must load and expose its player controls")
        if !pause.exists {
            play.click()
        }
        XCTAssertTrue(pause.waitForExistence(timeout: 15))

        for cycle in 1...20 {
            pause.click()
            XCTAssertTrue(play.waitForExistence(timeout: 5), "Pause failed in cycle \(cycle)")
            app.typeKey("f", modifierFlags: [])
            try await Task.sleep(for: .seconds(2))
            XCTAssertEqual(app.state, .runningForeground, "App stopped in cycle \(cycle)")

            let exitFullscreen = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "Exit full screen")).firstMatch
            XCTAssertTrue(exitFullscreen.waitForExistence(timeout: 5), "Fullscreen entry failed in cycle \(cycle)")
            for (screenIndex, screen) in XCUIScreen.screens.enumerated() {
                let attachment = XCTAttachment(screenshot: screen.screenshot())
                attachment.name = "Paused fullscreen cycle \(cycle), display \(screenIndex + 1)"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
            app.typeKey("f", modifierFlags: [])
            try await Task.sleep(for: .seconds(2))
            XCTAssertFalse(exitFullscreen.exists, "Fullscreen exit failed in cycle \(cycle)")
            XCTAssertTrue(play.waitForExistence(timeout: 5))
            play.click()
            XCTAssertTrue(pause.waitForExistence(timeout: 5))
            try await Task.sleep(for: .milliseconds(500))
        }
    }

    @MainActor
    func testRepeatedCommandSTogglesTabsAroundWebView() async throws {
        let app = makeApplication()
        app.launch()
        app.activate()
        XCTAssertEqual(app.state, .runningForeground)

        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 10))
        XCTAssertTrue(window.isHittable, "The browser window must be visible for keyboard input")
        let tabs = app.descendants(matching: .any).matching(identifier: "browser.tab")
        XCTAssertTrue(tabs.firstMatch.waitForExistence(timeout: 10))

        for press in 1...12 {
            app.activate()
            XCTAssertEqual(app.state, .runningForeground, "Browser lost foreground before press \(press)")
            XCTAssertTrue(window.isHittable, "Browser window lost focus before press \(press)")
            app.typeKey("s", modifierFlags: .command)
            XCTAssertEqual(app.state, .runningForeground, "Browser lost foreground after press \(press)")

            let shouldShowTabs = press.isMultiple(of: 2)
            let expectedState = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "exists == %@", NSNumber(value: shouldShowTabs)),
                object: tabs.firstMatch
            )
            XCTAssertEqual(
                XCTWaiter.wait(for: [expectedState], timeout: 5),
                .completed,
                "Tab visibility did not change on Command-S press \(press)"
            )

            // Catch a second, delayed toggle after the expected state appears.
            try await Task.sleep(for: .milliseconds(500))
            XCTAssertEqual(
                tabs.firstMatch.exists,
                shouldShowTabs,
                "Tab visibility reversed after Command-S press \(press)"
            )
        }
    }

    @MainActor
    func test100TabsDontOverflow() async throws {
        let app = makeApplication()
        app.launchEnvironment["UI_TESTING"] = "1"
        app.launch()

        for _ in 1...99 {
            try await Task.sleep(for: .seconds(0.11))
            app.typeKey("t", modifierFlags: .command)
        }

        let tabs = app.descendants(matching: .any).matching(identifier: "browser.tab")
        let count = tabs.count

        XCTAssert(count == 100, "Count Was: \(count)")

        let window = app.windows.firstMatch
        let frame = window.frame

        /// get the maxX
        let maxX = frame.maxX

        for i in 0..<tabs.count {
            let tab = tabs.element(boundBy: i)
            let frame = tab.frame

            XCTAssertLessThanOrEqual(
                frame.maxX,
                maxX,
                "Tab \(i) overflows the window!"
            )
        }
    }

    @MainActor
    func test10Tabs() async throws {
        let app = makeApplication()
        app.launchEnvironment["UI_TESTING"] = "1"
        app.launch()

        let tabs = app.descendants(matching: .any).matching(identifier: "browser.tab")
        let countBefore = tabs.count

        /// we create 1 at the start so that means 10 in total
        for _ in 1...9 {
            try await Task.sleep(for: .seconds(0.5))
            app.typeKey("t", modifierFlags: .command)
        }

        let tabsAfter = app.descendants(matching: .any).matching(identifier: "browser.tab")
        let countAfter = tabsAfter.count

        XCTAssert(countAfter > countBefore)
        XCTAssert(countAfter == 10)
    }
}
