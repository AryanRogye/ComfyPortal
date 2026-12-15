# Standalone ComfyPortal releases

Before building, refresh the bundled third-party notices so they match the
resolved Swift packages:

```sh
python3 Scripts/release/generate_third_party_notices.py
```

If `NetworkBlockingRules.json` changed, also copy it and `Scripts/uBlock/` into
`ComfyPortalPublic/NetworkBlockingRules/` so the published GPL source matches the
shipped rules.

From the project root:

```sh
./create_release.sh
```

To build, install at `/Applications/ComfyPortal.app`, and launch the new release:

```sh
./create_release.sh --open
```

`--open` also respects `--output` when selecting which verified app to install.
The installer stages and verifies the full bundle before replacing the installed
copy, so older bundled WebKit files cannot remain from an earlier release.

The output is `build/release/ComfyPortal.app`. This is an ordinary arm64 Release
build, not an archive. The build log is `build/release-build.log`, and subsequent
builds reuse `build/release-derived-data`.

The packager reads `references/WebKit/WebKitBuild/cmake-mac/Release`, copies the custom
WebKit runtime and its transitive framework/dylib dependencies, materializes the
framework's external XPC service links, and rewrites the bundled Mach-O load
commands to use paths relative to each loader. It does not modify the original
WebKit build products or the app in `/Applications`. Headers, modules, tests,
build intermediates, and debug symbols are excluded from the runtime copy.

Nested code is signed inside out using your Developer ID Application identity.
WebContent services retain JIT support; development debugger access is removed.
The app needs no `DYLD_*` environment variables and keeps library validation
enabled, since all bundled code is re-signed with the same identity.

The packaged macOS signature also omits `com.apple.developer.web-browser`.
That managed entitlement in the source project requires a matching provisioning
profile; carrying it into this Developer ID app caused macOS to reject launch
with “Unsatisfied entitlements”. HTTP/HTTPS handler declarations in Info.plist
are retained, and the source entitlement file is not modified.

Passkeys require a Developer ID provisioning profile for the app ID and signing
certificate with `com.apple.developer.web-browser.public-key-credential` enabled.
Install it in Xcode or pass `--provisioning-profile PATH` to `create_release.sh`.

Before publishing the output, the script verifies dependency paths and the deep
code signature, then runs an isolated test app with a copy of the packaged
frameworks and its own signature without browser entitlements. The test calls the custom PiP selector, loads a page from a local HTTP
server, executes JavaScript, canvas and WebGL code, and checks the WebContent,
GPU and Networking process paths. It uses a nonpersistent website data store and does not access ComfyPortal's
browser profile. A failed build, signature, or runtime check fails the release;
the previous output app is retained until verification succeeds.

To package a Release app you already built:

```sh
./create_release.sh --app /path/to/ComfyPortal.app
```

Other options:

```sh
./create_release.sh --help
./create_release.sh --output /path/to/output/ComfyPortal.app
./create_release.sh --webkit-products /path/to/WebKitBuild/cmake-mac/Release
./create_release.sh --identity 'Developer ID Application: Your Name (TEAMID)'
```

The current WebKit products are arm64 and require macOS 27. Packaging cannot make
them compatible with older systems or Intel Macs; those need compatible WebKit
and app builds.

The normal build is Developer ID signed. To build an update, move the app into
`updates/ComfyPortal.app`, create a signed DMG, notarize and staple it, and generate
the Sparkle appcast in `ComfyPortalPublic/updates`, run:

```sh
./create_release.sh -u
```

First store notarization credentials in Keychain (interactive prompts):

```sh
xcrun notarytool store-credentials "ComfyPortal-notary"
```

Use your developer Apple ID, Team ID, and an app-specific password. Do not put
credentials in this repository. To use an existing Keychain profile:

```sh
./create_release.sh -u --notary-profile "existing-profile"
```

`NOTARY_PROFILE` also selects the profile. `-u`, `--u`, and `--update` are aliases;
update mode takes precedence over `--open`. Notarization submissions and Apple’s
logs are saved in `build/notarization`. Rejected submissions stop the workflow
before the DMG is copied into the public repository or the appcast is generated.
The appcast signs the final stapled DMG. Commit and push the public repository
separately to publish it.

To retry packaging the existing app without rebuilding:

```sh
./updates/create_dmg.sh
```
