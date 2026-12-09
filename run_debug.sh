#!/bin/bash
set -euo pipefail

scratch=false
if [[ "${1:-}" == --scratch ]]; then
    scratch=true
    shift
fi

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
python3 - "$settings_file" "$scratch" "$@" <<'PY'
from contextlib import nullcontext
import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
from uuid import uuid4

with open(sys.argv[1]) as source:
    targets = json.load(source)
settings = next(item["buildSettings"] for item in targets
                if item["target"] == "ComfyPortalMacOS")
build_dir = Path(settings["TARGET_BUILD_DIR"])
executable = build_dir / settings["EXECUTABLE_PATH"]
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
scratch = sys.argv[2] == "true"
scratch_directory = (TemporaryDirectory(prefix="comfyportal-scratch-", dir=Path(sys.argv[1]).parent.parent)
                     if scratch else nullcontext())
try:
    with scratch_directory as directory:
        if scratch:
            # Copy the app so SwiftPM targets keep their original product names.
            app = build_dir / settings["FULL_PRODUCT_NAME"]
            scratch_app = Path(directory) / "ComfyPortal Scratch.app"
            subprocess.run(["ditto", str(app), str(scratch_app)], check=True)
            bundle_id = f'{settings["PRODUCT_BUNDLE_IDENTIFIER"]}.Scratch.{uuid4()}'
            info_plist = scratch_app / "Contents/Info.plist"
            subprocess.run(["plutil", "-replace", "CFBundleIdentifier", "-string",
                            bundle_id, str(info_plist)], check=True)
            subprocess.run(["codesign", "--force", "--sign", "-", str(scratch_app)], check=True)
            executable = scratch_app / executable.relative_to(app)
            print(f"Scratch preferences domain: {bundle_id}", flush=True)

        print(f"Launching {executable} without a debugger (Ctrl-C to stop).", flush=True)
        result = subprocess.run([str(executable), *sys.argv[3:]], env=environment)
except KeyboardInterrupt:
    raise SystemExit(130)
raise SystemExit(result.returncode if result.returncode >= 0 else 128 - result.returncode)
PY
