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
