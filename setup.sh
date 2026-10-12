#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd "$(dirname "$0")" && pwd)"
"$project_root/Scripts/uBlock/install-ubol.sh"

rules_json="$project_root/Shared/Features/WebKit/NetworkFiltering/NetworkBlockingRules.json"
if [[ ! -f "$rules_json" ]]; then
  echo "Missing built-in network rules: $rules_json" >&2
  exit 1
fi

echo "Setup complete. Open ComfyPortal.xcodeproj and build ComfyPortalMacOS."
