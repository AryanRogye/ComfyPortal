#!/bin/bash
set -euo pipefail

project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
build_args=(
    -project "$project_root/ComfyPortal.xcodeproj"
    -scheme ComfyPortalMacOS
    -configuration Debug
    -destination 'platform=macOS,arch=arm64'
    -derivedDataPath "$project_root/build/debug-derived-data"
    -skipPackageUpdates
)

echo "Building ComfyPortal Debug..."
xcodebuild "${build_args[@]}" build

# Asking xcodebuild for build settings takes several seconds, so cache them and
# refresh only when the project file or an xcconfig is newer than the cache.
settings_file="$project_root/build/debug-derived-data/comfyportal-debug-settings.json"
if [[ ! -s "$settings_file" ]] || [[ -n "$(find "$project_root/ComfyPortal.xcodeproj/project.pbxproj" "$project_root/Config" -newer "$settings_file" -print -quit)" ]]; then
    xcodebuild "${build_args[@]}" -showBuildSettings -json > "$settings_file.tmp"
    mv "$settings_file.tmp" "$settings_file"
fi

# Resolve the actual product name and custom WebKit location from Xcode.
# Launch the executable directly so its environment reaches dyld without LLDB.
python3 - "$settings_file" "$@" <<'PY'
import json
import os
from pathlib import Path
import subprocess
import sys

with open(sys.argv[1]) as source:
    targets = json.load(source)
settings = next(item["buildSettings"] for item in targets
                if item["target"] == "ComfyPortalMacOS")
executable = Path(settings["TARGET_BUILD_DIR"]) / settings["EXECUTABLE_PATH"]
products = settings["CUSTOM_WEBKIT_PRODUCTS"]
if not executable.is_file():
    raise SystemExit(f"Debug executable not found: {executable}")
if not (Path(products) / "WebKit.framework/WebKit").is_file():
    raise SystemExit(f"Custom WebKit runtime not found: {products}")

environment = os.environ.copy()
for key in ("DYLD_FRAMEWORK_PATH", "DYLD_LIBRARY_PATH",
            "__XPC_DYLD_FRAMEWORK_PATH", "__XPC_DYLD_LIBRARY_PATH"):
    environment[key] = products
environment["WEBKIT_UNSET_DYLD_FRAMEWORK_PATH"] = "YES"
print(f"Launching {executable} without a debugger (Ctrl-C to stop).", flush=True)
try:
    result = subprocess.run([str(executable), *sys.argv[2:]], env=environment)
except KeyboardInterrupt:
    raise SystemExit(130)
raise SystemExit(result.returncode if result.returncode >= 0 else 128 - result.returncode)
PY
