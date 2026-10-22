#!/bin/bash
set -euo pipefail

OPEN_APP=false
package_args=()
project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
release_app="$project_root/build/release/ComfyPortal.app"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --open)
            OPEN_APP=true
            shift
            ;;
        --output)
            if [[ $# -lt 2 ]]; then
                echo "--output requires a path" >&2
                exit 2
            fi
            release_app="$2"
            package_args+=("$1" "$2")
            shift 2
            ;;
        --output=*)
            release_app="${1#--output=}"
            package_args+=("$1")
            shift
            ;;
        *)
            package_args+=("$1")
            shift
            ;;
    esac
done

# Builds normally (no archive), then packages and signs a standalone app.
# Run ./create_release.sh --help for paths and signing overrides.
# macOS ships Bash 3.2, where expanding an empty array trips `set -u`.
python3 "$project_root/Scripts/release/package_release.py" ${package_args[@]+"${package_args[@]}"}

if [ "$OPEN_APP" = true ]; then
    "$project_root/Scripts/release/move_to_applications.sh" "$release_app"
    echo "Launching ComfyPortal"
    open /Applications/ComfyPortal.app
fi
