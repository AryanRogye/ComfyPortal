#!/bin/bash
set -euo pipefail

project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source_app="${1:-$project_root/build/release/ComfyPortal.app}"
destination="${2:-/Applications/ComfyPortal.app}"

if [[ ! -f "$source_app/Contents/MacOS/ComfyPortal" ]]; then
    echo "Release app not found: $source_app" >&2
    exit 1
fi

# Verify the complete staged bundle before replacing the installed version.
# ditto over an existing bundle can leave files from an older WebKit runtime.
staging="$(mktemp -d "$(dirname "$destination")/.comfy-install.XXXXXX")"
backup="$staging/previous.app"
cleanup() {
    if [[ -d "$backup" && ! -e "$destination" ]]; then
        mv "$backup" "$destination"
    fi
    rm -rf "$staging"
}
trap cleanup EXIT
ditto "$source_app" "$staging/ComfyPortal.app"
codesign --verify --deep --strict "$staging/ComfyPortal.app"

# Stop only this installed app, leaving an Xcode debug instance alone.
python3 - "$destination/Contents/MacOS/ComfyPortal" <<'PY'
import os
import signal
import subprocess
import sys
import time

target = sys.argv[1]
for line in subprocess.check_output(["ps", "-axo", "pid=,comm="], text=True).splitlines():
    pid, executable = line.strip().split(None, 1)
    if executable != target:
        continue
    pid = int(pid)
    try:
        os.kill(pid, signal.SIGTERM)
        for _ in range(100):
            try:
                os.kill(pid, 0)
            except ProcessLookupError:
                break
            time.sleep(0.1)
        else:
            sys.exit("Installed app did not quit; installation stopped")
    except ProcessLookupError:
        pass
PY

if [[ -e "$destination" ]]; then
    mv "$destination" "$backup"
fi
mv "$staging/ComfyPortal.app" "$destination"
echo "Installed $destination"
