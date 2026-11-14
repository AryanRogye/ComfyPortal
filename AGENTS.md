# Repository Guidelines

## Project Structure & Module Organization

The macOS app lives in `ComfyPortalMacOS/`, with SwiftUI views, platform extensions, and app resources. Cross-platform features live in `Shared/`; `LoggingCore/` is a local Swift package. The Xcode project and shared schemes are in `ComfyPortal.xcodeproj/`. Unit tests live in `ComfyPortalTests/` and `LoggingCore/Tests/`; macOS UI tests are in `ComfyPortalMacOSUITests/`. Build configuration is in `Config/`, and maintenance and release scripts are in `Scripts/`.

## What ComfyPortal is

ComfyPortal is a macOS browser built natively in swift. ComfyPortal is a clean representation of what a browser should feel like on macOS

## Build, Test, and Development Commands

- `./setup.sh` prepares the checkout as described in the README.
- Open `ComfyPortal.xcodeproj` and run the `ComfyPortalMacOS` scheme for local development.
- `xcodebuild -project ComfyPortal.xcodeproj -scheme ComfyPortalMacOS -destination 'platform=macOS' build` builds the macOS app. Replace `build` with `test` to run the scheme's unit and UI tests.
- `swift test --package-path LoggingCore` runs the logging package tests.
- `node --test Scripts/tests/pictureInPicture.test.cjs` runs the JavaScript picture-in-picture tests.

The app uses a custom WebKit build. Follow the README and `Config/CustomWebKit.xcconfig` to configure its products before building or testing. Release packaging instructions are in `Scripts/release/README.md`.

## Coding Style & Naming

- Follow the surrounding Swift code: four-space indentation, `UpperCamelCase` for types, and `lowerCamelCase` for properties and methods. Group related functionality by feature and keep macOS-specific code in `ComfyPortalMacOS/`. Name Swift files after their primary type where practical. Preserve existing conventions in scripts and configuration files.
- When naming swift functions, name them for what they are. long swift functions are ok

  For example:
  ```swift
  makeSureNoteNameIsValid() {}
  ```

  ```swift
  isRegularMarkdownFile() {}
  ```

## Swift Style

- Match the existing file style.
- Use `///` comments above important functions, especially helpers that are not obvious.
- Include small examples in comments when they clarify behavior.
- Prefer comments that are short, practical, and tied to what the code does.
- Avoid noisy comments that simply restate a line of code.
- Keep code ASCII unless the surrounding file already uses non-ASCII for a clear reason.
- Avoid extracting one-off logic into computed properties, variables, or tiny helper functions when the logic is simple and only used once. Keep it inline when doing so makes the code easier to follow.

  For example, avoid:

  ```swift
  private var isReadable: Bool {
      text.count > 10 && !text.isEmpty
  }

  // ...one single usage 100 lines later

  if isReadable {
      ...
  }
  ```

  Rather, keep the condition where it matters if it's simple and only used once:

  ```swift
  if text.count > 10 && !text.isEmpty {
      ...
  }
  ```

- Break up long classes/structs/actors into extensions that make the file easier for humans to scan.

## Organizing Large Swift Types

For large classes, structs, and actors:

- Keep stored state, initialization, and the primary public entry points in
  the main declaration.
- Move related behavior into extensions.
- Use clear, human-readable section names that make the file easy to scan.
  Category-style names are encouraged when they make the structure obvious,
  such as `Menubar Actions`, `Delegate Functions`, or `Update Observation`.
- Order sections according to the type's setup and usage flow.
- Avoid extracting trivial one-use logic solely to create another helper.

## Public-Safe Paths

Never hardcode a developer-specific path such as:

```swift
"/Users/aryanrogye/..."
```


## Default Workflow

- Read the relevant Swift files before editing.
- Keep changes tightly scoped to the user's request.
- Do not rewrite unrelated views or refactor broad areas unless explicitly asked.

## Testing Guidelines

Add focused tests for behavior changes. Use the existing Swift Testing and XCTest patterns, with descriptive test names. Every macOS UI test class must inherit from `ComfyPortalUITestCase` and launch apps through `makeApplication()` so tests load the custom WebKit build; see `ComfyPortalMacOSUITests/README.md`. Run the relevant tests above before submitting changes.

`RegularTab` and `PinnedTab` are value types. In `TabManager` tests, re-read tabs from the manager after an operation that changes them before asserting on their properties. A local tab captured before the operation is a copy and may contain stale state. Its `WebViewModel` is a reference, so retain that reference when a test needs to check pane identity.

## Commits & Pull Requests

Recent commits use short, informal descriptions of the change (for example, `fixing tests`); write a concise, specific summary. Pull requests should explain the behavior changed and how it was tested, link related issues when available, and include screenshots or recordings for visible macOS UI changes.

## Writing Whats New
Refer to the README.md for this
