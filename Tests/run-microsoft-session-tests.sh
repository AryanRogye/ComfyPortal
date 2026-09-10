#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
test_dir=$(mktemp -d /tmp/comfy-microsoft-session-tests.XXXXXX)
trap 'rm -rf "$test_dir"' EXIT
xcrun swiftc -parse-as-library -target arm64-apple-macos14.0 \
  ComfyPortal/Features/WebKit/MicrosoftSessionSnapshot.swift \
  ComfyPortal/Features/WebKit/MicrosoftSessionKeychain.swift \
  ComfyPortal/Features/WebKit/MicrosoftSessionStore.swift \
  Tests/MicrosoftSessionTests.swift -o "$test_dir/session-tests"
"$test_dir/session-tests"
