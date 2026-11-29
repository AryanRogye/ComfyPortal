# ComfyPortal
[ComfyPortal Public](https://github.com/AryanRogye/ComfyPortalPublic)

## Build Instructions

run:
```bash
./setup.sh
```


### Custom WebKit on macOS

Build your CMake WebKit checkout first. The macOS app uses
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
- Create a new markdown file inside of WhatsNew/

For example:

```markdown
# ComfyPortal 1.7 — What's New

- **Improved Tab Switcher:** Find your tabs more easily with larger previews and more reliable snapshots.
- **Keep Your Place:** Fixed an issue that could cause webpages to lose their scroll position when switching tabs.
```

