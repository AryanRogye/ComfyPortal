# macOS UI tests

Every UI test class in this target must inherit from `ComfyPortalUITestCase` and create the app with `makeApplication()`.

```swift
import XCTest

final class ExampleUITests: ComfyPortalUITestCase {
    func testExample() throws {
        let app = makeApplication()
        app.launchEnvironment["UI_TESTING"] = "1"
        app.launch()

        // Assert app behavior here.
    }
}
```

## Why this is required

ComfyPortal uses a custom WebKit build. Xcode overrides the scheme's dynamic library search paths when launching the app through UI tests, so creating and launching `XCUIApplication()` directly can load system WebKit instead of the custom build.

`ComfyPortalUITestCase.makeApplication()` reads `CustomWebKitProducts` from the test bundle's Info.plist, populated from `CUSTOM_WEBKIT_PRODUCTS` in `Config/CustomWebKit.xcconfig`. It explicitly configures the app's `DYLD_FRAMEWORK_PATH`, `DYLD_LIBRARY_PATH`, corresponding `__XPC_` paths, and `WEBKIT_UNSET_DYLD_FRAMEWORK_PATH` before launch.

Inheriting from the base class also provides main actor isolation and stops tests after the first assertion failure. If you override setup or teardown, call the superclass implementation to preserve shared behavior.

Inheritance alone does not configure an app instance: always use `makeApplication()` for every app launch, including performance measurements.
