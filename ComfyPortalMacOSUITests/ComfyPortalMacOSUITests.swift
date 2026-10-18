//
//  ComfyPortalMacOSUITests.swift
//  ComfyPortalMacOSUITests
//
//  Created by Aryan Rogye on 10/14/26.
//

import XCTest

final class ComfyPortalMacOSUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor
    func testLaunchPerformance() throws {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }

    @MainActor
    func test100TabsDontOverflow() async throws {
        let app = XCUIApplication()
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
        let app = XCUIApplication()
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

    @MainActor
    func testRepeatedCommandSTogglesTabsAroundWebView() async throws {
        let app = XCUIApplication()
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
}
