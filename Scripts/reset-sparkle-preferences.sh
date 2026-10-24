#!/bin/bash
set -euo pipefail

# Quit ComfyPortal before running so it cannot write its old preferences back.
# Pass a bundle identifier to target another build (for example, a development build).
bundle_id="${1:-com.aryanrogye.ComfyPortalMacOS}"

if [[ $# -gt 1 || -z "$bundle_id" ]]; then
    echo "Usage: $0 [bundle-identifier]" >&2
    exit 1
fi

# The release is not sandboxed. An old sandbox container can cause defaults to
# resolve the bundle identifier to the wrong domain, so use the explicit path.
preferences_domain="$HOME/Library/Preferences/$bundle_id"

if [[ -f "$preferences_domain.plist" ]]; then
    if ! defaults read "$preferences_domain" >/dev/null; then
        echo "Cannot read preferences; no reset performed." >&2
        exit 1
    fi
fi

for key in SUEnableAutomaticChecks SUAutomaticallyUpdate SUSendProfileInfo; do
    if defaults read "$preferences_domain" "$key" >/dev/null 2>&1; then
        defaults delete "$preferences_domain" "$key"
        echo "Cleared $key"
    else
        echo "$key is already unset"
    fi
done

# Sparkle normally asks on the second launch. Mark the first launch complete
# so the permission prompt is eligible on the very next launch.
defaults write "$preferences_domain" SUHasLaunchedBefore -bool true

echo "Reset Sparkle preferences for $bundle_id. Launch ComfyPortal to test the prompt."
