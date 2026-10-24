//
//  ComfyPortalUITestCase.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/23/26.
//

import XCTest

@MainActor
class ComfyPortalUITestCase: XCTestCase {
    @MainActor
    func makeApplication() -> XCUIApplication {
        let app = XCUIApplication()
        guard let products = Bundle(for: Self.self)
            .object(forInfoDictionaryKey: "CustomWebKitProducts") as? String,
              !products.isEmpty else {
            preconditionFailure("Missing CUSTOM_WEBKIT_PRODUCTS in the UI test bundle")
        }

        for key in [
            "DYLD_FRAMEWORK_PATH", "DYLD_LIBRARY_PATH",
            "__XPC_DYLD_FRAMEWORK_PATH", "__XPC_DYLD_LIBRARY_PATH"
        ] {
            app.launchEnvironment[key] = products
        }
        app.launchEnvironment["WEBKIT_UNSET_DYLD_FRAMEWORK_PATH"] = "YES"
        return app
    }


    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }
}
