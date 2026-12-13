"""Type-check selected app files using the latest local Xcode Debug build.

Run python3 Scripts/check-swift.py path/to/View.swift after building in Xcode.
Rebuild after changing dependencies, target membership or build settings.
This skips linking, resource processing and checks in other files.
"""

import argparse
import gzip
import re
import shlex
import subprocess
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def debug_arguments():
    # Xcode records the resolved SDK, package paths and macro plugins here.
    derived = Path.home() / "Library/Developer/Xcode/DerivedData"
    logs = derived.glob("ComfyPortal-*/Logs/Build/*.xcactivitylog")
    compiler = subprocess.check_output(["xcrun", "--find", "swiftc"], text=True).strip()
    for log in sorted(logs, key=lambda path: path.stat().st_mtime, reverse=True):
        try:
            with gzip.open(log) as stream:
                data = stream.read()
        except (OSError, EOFError):
            continue
        for line in re.findall(rb"builtin-SwiftDriver -- [^\r\n]+", data):
            if b"-module-name ComfyPortal " not in line or b"-DDEBUG " not in line:
                continue
            args = shlex.split(line.decode())
            if args[2] != compiler:
                continue
            if "-working-directory" in args and args[args.index("-working-directory") + 1] == str(ROOT):
                return args
    raise SystemExit("Build ComfyPortalMacOS in Debug with Xcode first.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("files", nargs="+", type=Path)
    options = parser.parse_args()
    selected = {path.resolve() for path in options.files}
    args = debug_arguments()
    file_list = next(Path(arg[1:]) for arg in args if arg.endswith(".SwiftFileList"))
    if not file_list.exists():
        parser.error("Missing Debug file list. Rebuild in Xcode.")
    sources = shlex.split(file_list.read_text())
    for path in selected:
        if str(path) not in sources:
            parser.error(f"{path} is outside the last Debug build.")

    # Only forward type-checking inputs. Leave Xcode's build outputs untouched.
    command = [str(Path(args[2]).with_name("swift-frontend")), "-typecheck"]
    values = {
        "-module-name", "-sdk", "-target", "-swift-version", "-I", "-F",
        "-Xcc", "-import-objc-header", "-enable-upcoming-feature",
        "-enable-experimental-feature", "-module-cache-path",
    }
    tokens = iter(args[3:])
    for arg in tokens:
        if arg in values:
            command.extend([arg, next(tokens)])
        elif arg == "-Xfrontend":
            command.append(next(tokens))
        elif arg in {"-DDEBUG", "-enable-testing", "-enable-bare-slash-regex"}:
            command.append(arg)
        elif arg.startswith("-default-isolation="):
            command.extend(arg.split("=", 1))
    modules = file_list.with_name("ComfyPortal-dependencies-1.json")
    if not modules.exists():
        parser.error("Missing precompiled Debug dependencies. Rebuild in Xcode.")
    # Clang builds explicit modules for the SDK version, not the deployment target.
    sdk = Path(args[args.index("-sdk") + 1])
    version = sdk.stem.removeprefix("MacOSX")
    platform = sdk.parents[1] / "usr"
    command.extend([
        "-external-plugin-path", f"{platform}/lib/swift/host/plugins#{platform}/bin/swift-plugin-server",
        "-clang-target", f"arm64-apple-macos{version}",
        "-disable-implicit-swift-modules", "-Xcc", "-fno-implicit-modules",
        "-Xcc", "-fno-implicit-module-maps", "-explicit-swift-module-map-file", str(modules),
    ])
    for source in sources:
        if Path(source) in selected:
            command.append("-primary-file")
        command.append(source)
    raise SystemExit(subprocess.call(command, cwd=ROOT))


if __name__ == "__main__":
    main()
