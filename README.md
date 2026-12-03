# ComfyPortal

ComfyPortal is a native macOS web browser built with SwiftUI, AppKit, and a
modified version of WebKit.

- Download the app from the [releases page](https://github.com/AryanRogye/ComfyPortalPublic/releases/latest)
  on [ComfyPortalPublic](https://github.com/AryanRogye/ComfyPortalPublic).
- The modified WebKit lives in [ComfyWebKit](https://github.com/AryanRogye/ComfyWebKit).

## Build Instructions

run:
```bash
./setup.sh
```


### Custom WebKit on macOS

Clone [ComfyWebKit](https://github.com/AryanRogye/ComfyWebKit) into
`references/WebKit` and build it with CMake first:

```sh
git clone https://github.com/AryanRogye/ComfyWebKit references/WebKit
```

The macOS app uses
`references/WebKit/WebKitBuild/cmake-mac/Release` for both Debug and Release
app builds. Open `ComfyPortal.xcodeproj` and run the
`ComfyPortalMacOS-CustomWebKit` scheme; its runtime environment uses the same
products directory.

If your CMake output moves, update `CUSTOM_WEBKIT_PRODUCTS` in
`Config/CustomWebKit.xcconfig`. For command-line builds, you can override it:

```sh
xcodebuild -project ComfyPortal.xcodeproj -scheme ComfyPortalMacOS-CustomWebKit \
  -configuration Debug -destination 'platform=macOS,arch=arm64' \
  CUSTOM_WEBKIT_PRODUCTS=/absolute/path/to/cmake-mac/Release build
```

To package a standalone app, run `./create_release.sh`. It defaults to the same
CMake Release directory; use `--webkit-products /absolute/path/to/products`
for another location. See [release instructions](Scripts/release/README.md).

### Updates

Save Credentials For Notarization:
```bash
xcrun notarytool store-credentials "ComfyPortal-notary"
```

then run:
```bash
./create_release.sh -u
```

### Writing What's New

Write release notes for people using ComfyPortal, not as a list of code changes.
Use a level-one heading (`# ComfyPortal version — What's New`), replacing the version number for
each release. List the changes as concise bullets:

- Look at the last time the version was changed and see changes since then to describe them
- Start each bullet with a short, descriptive label, followed by a colon.
- Explain what changed and how it helps the user in plain language.
- For fixes, describe the problem users may have noticed and its resolution.
- Include a setting, shortcut, or other next step when users need one.
- Avoid internal implementation details, jargon, and unsupported claims.
- Group related bullets under descriptive subheadings when a release has several themes.
- Create a new Markdown file in `WhatsNew/` named after the app version.
- Run `python3 WhatsNew/generate_configs.py` after updating the notes and include the generated
  JSON in your change. Xcode bundles the `WhatsNew/ReleaseNotes/` folder, so new versions need
  no project edits. Use `python3 WhatsNew/generate_configs.py --check` to verify the configs.

#### The intro is the punchline

Put one line under the title before any bullets. It is the first thing people read and it prints
large on the What's New page, so treat it like a punchline, not a summary:

- One sentence, roughly 80 to 120 characters.
- Give it rhythm. A run of three short beats works well, with the last one landing a small joke or
  twist.
- Speak to the person using the app, and keep it warm and a little playful. Never be smug.
- Hint at the theme of the release instead of listing features. The bullets do the listing.

Good:

- `Tabs remember more, forget less, and the address bar finally keeps up.`
- `A little less tab chaos. The 47 tabs you already have are between you and your Mac.`

Avoid:

- `This release includes several improvements and bug fixes.` (says nothing)
- `We added tab restore, faster find on page, and fixed downloads.` (a feature list, not a line)

For example:

```markdown
# ComfyPortal 1.7 — What's New

Your tabs got easier to find and harder to lose.

- **Improved Tab Switcher:** Find your tabs more easily with larger previews and more reliable snapshots.
- **Keep Your Place:** Fixed an issue that could cause webpages to lose their scroll position when switching tabs.
```

