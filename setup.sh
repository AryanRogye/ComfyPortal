#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd "$(dirname "$0")" && pwd)"

missing_dependencies=()

if ! command -v xcodebuild >/dev/null 2>&1 || ! xcodebuild -version >/dev/null 2>&1; then
  missing_dependencies+=("Xcode (install it from the App Store and select it with xcode-select)")
fi

for command_name in git node npm; do
  if ! command -v "$command_name" >/dev/null 2>&1; then
    missing_dependencies+=("$command_name")
  fi
done

if [[ ! -f "${NVM_DIR:-$HOME/.nvm}/nvm.sh" ]]; then
  missing_dependencies+=("nvm (install from https://github.com/nvm-sh/nvm)")
fi

if (( ${#missing_dependencies[@]} > 0 )); then
  echo "Missing setup dependencies:" >&2
  printf '  - %s\n' "${missing_dependencies[@]}" >&2
  exit 1
fi

rules_json="$project_root/Shared/Features/WebKit/NetworkFiltering/NetworkBlockingRules.json"
if [[ ! -f "$rules_json" ]]; then
  echo "Missing built-in network rules: $rules_json" >&2
  exit 1
fi

"$project_root/ComfyPortalMacOS/Features/NotesEditor/Web/move_dist_to_resources.sh"
"$project_root/ComfyPortalMacOS/Features/WhatsNew/Web/move_dist_to_resources.sh"

echo "Setup complete. Open ComfyPortal.xcodeproj and build ComfyPortalMacOS."
