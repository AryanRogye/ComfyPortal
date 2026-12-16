import XCTest

final class ComfyPortalOnboardingTest: ComfyPortalUITestCase {
    func testPrivacyChoicesAreOffAndCanBeSkipped() throws {
        let app = makeApplication()
        app.launchArguments += [
            "-seenOnboarding", "NO",
            "-analyticsEnabled", "NO",
            "-searchSuggestionsUseGoogle", "NO",
        ]
        app.launch()

        let getStarted = app.buttons["Get Started"]
        XCTAssertTrue(getStarted.waitForExistence(timeout: 15))
        app.typeKey(.return, modifierFlags: [])

        let continueButton = app.buttons["Continue"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 5))
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.staticTexts["Search your way"].waitForExistence(timeout: 5))
        app.typeKey(.return, modifierFlags: [])

        let analytics = app.descendants(matching: .any)["onboarding.analytics"]
        let suggestions = app.descendants(matching: .any)["onboarding.googleSuggestions"]
        XCTAssertTrue(analytics.waitForExistence(timeout: 5))
        XCTAssertTrue(suggestions.exists)
        XCTAssertEqual(String(describing: try XCTUnwrap(analytics.value)), "0")
        XCTAssertEqual(String(describing: try XCTUnwrap(suggestions.value)), "0")
        XCTAssertTrue(app.staticTexts["Example check-in payload"].exists)

        XCTAssertTrue(continueButton.isEnabled)
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(analytics.waitForNonExistence(timeout: 5))
    }
}
