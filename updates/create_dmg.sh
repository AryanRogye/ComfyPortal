#!/bin/bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
APP="ComfyPortal.app"
APP_SOURCE="${1:-$SCRIPT_DIR/$APP}"
DMG="ComfyPortal-Installer.dmg"
PUBLISH_DIR="$SCRIPT_DIR/../ComfyPortalPublic/updates"
DERIVED_DATA_DIR="${HOME}/Library/Developer/Xcode/DerivedData"
NOTARY_PROFILE="${NOTARY_PROFILE:-ComfyPortal-notary}"
LOG_DIR="$SCRIPT_DIR/../build/notarization"

# Fail before packaging when the Keychain profile has not been configured.
xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null

if ! [ -d "$APP_SOURCE" ]; then
    echo "$APP_SOURCE Not Found" >&2
    exit 1
fi
APP_SOURCE="$(cd -- "$APP_SOURCE" && pwd)"

BUILD_TEMP="$(mktemp -d "$SCRIPT_DIR/BUILD-TEMP.XXXXXX")"
cleanup() {
    rm -rf -- "$BUILD_TEMP"
}
trap cleanup EXIT

generate_appcast=$(find "$DERIVED_DATA_DIR" -path '*ComfyPortal-*/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_appcast' -print -quit)

if ! [ -x "$generate_appcast" ]; then
    echo "generate_appcast Not Found"
    exit 1
fi

codesign --verify --deep --strict "$APP_SOURCE"


mkdir -p "$BUILD_TEMP/source"
ditto "$APP_SOURCE" "$BUILD_TEMP/source/$APP"

cd "$BUILD_TEMP"

create-dmg \
    --volname "ComfyPortal Installer" \
    --window-pos 200 120 \
    --window-size 800 400 \
    --icon-size 100 \
    --icon "$APP" 200 190 \
    --hide-extension "$APP" \
    --app-drop-link 600 185 \
    "$DMG" \
    "./source/"

echo "Verifying Disk Image"
hdiutil verify "$DMG"

# Sign using the same Developer ID identity as the packaged application.
signing_identity=$(codesign -dvv "$APP_SOURCE" 2>&1 | python3 -c 'import sys; lines=sys.stdin.read().splitlines(); identity=next((line.removeprefix("Authority=").strip() for line in lines if line.startswith("Authority=Developer ID Application:")), None); sys.exit("No Developer ID Application authority found in app signature") if identity is None else print(identity)')
codesign --sign "$signing_identity" --timestamp "$DMG"
codesign --verify --strict "$DMG"

mkdir -p "$LOG_DIR"
submission="$LOG_DIR/submission-$(date +%Y%m%d-%H%M%S)-$$.json"
echo "Submitting DMG for notarization (Keychain profile: $NOTARY_PROFILE)"
xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" \
    --wait --output-format json > "$submission"
submission_id=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["id"])' "$submission")
status=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["status"])' "$submission")
xcrun notarytool log "$submission_id" --keychain-profile "$NOTARY_PROFILE" \
    "$LOG_DIR/$submission_id.json"
if [[ "$status" != Accepted ]]; then
    echo "Notarization $status. See $LOG_DIR/$submission_id.json" >&2
    exit 1
fi
xcrun stapler staple "$DMG"
xcrun stapler validate "$DMG"
spctl --assess --type open --context context:primary-signature "$DMG"

mkdir -p "$PUBLISH_DIR"
mv "$DMG" "$PUBLISH_DIR/"
# Reuse the published feed and retain any generated delta files alongside it.
"$generate_appcast" "$PUBLISH_DIR"

echo "Built successfully: $PUBLISH_DIR"
