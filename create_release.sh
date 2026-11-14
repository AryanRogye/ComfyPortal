#!/bin/bash
set -euo pipefail

OPEN_APP=false
UPDATE=false
NOTARY_PROFILE="${NOTARY_PROFILE:-ComfyPortal-notary}"
package_args=()
project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
release_app="$project_root/build/release/ComfyPortal.app"

# -u, --u, and --update work the same way

while [[ $# -gt 0 ]]; do
    case "$1" in
        --open)
            OPEN_APP=true
            shift
            ;;
        -u|--u|--update)
            UPDATE=true
            shift
            ;;
        --notary-profile)
            if [[ $# -lt 2 || -z "$2" ]]; then
                echo "--notary-profile requires a Keychain profile name" >&2
                exit 2
            fi
            NOTARY_PROFILE="$2"
            shift 2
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

if [ "$UPDATE" = "true" ]; then
    OPEN_APP=false
fi

# Builds normally (no archive), then packages and signs a standalone app.
# Run ./create_release.sh --help for paths and signing overrides.
# macOS ships Bash 3.2, where expanding an empty array trips `set -u`.
python3 "$project_root/Scripts/release/package_release.py" ${package_args[@]+"${package_args[@]}"}

if [ "$UPDATE" = true ]; then
    update_app="$project_root/updates/ComfyPortal.app"
    mkdir -p "$project_root/updates"
    # Resolve paths before comparing so --output can point at updates itself.
    release_app="$(cd -- "$release_app" && pwd -P)"
    update_parent="$(cd -- "$project_root/updates" && pwd -P)"
    update_app="$update_parent/ComfyPortal.app"
    if [[ "$release_app" != "$update_app" ]]; then
        rm -rf -- "$update_app"
        mv -- "$release_app" "$update_app"
    fi
    NOTARY_PROFILE="$NOTARY_PROFILE" "$project_root/updates/create_dmg.sh" "$update_app"
    open "$project_root/ComfyPortalPublic/updates/"
    python3 "$project_root/Scripts/release/open_github_release.py"
fi

if [ "$OPEN_APP" = true ]; then
    "$project_root/Scripts/release/move_to_applications.sh" "$release_app"
    echo "Launching ComfyPortal"
    open /Applications/ComfyPortal.app
fi
