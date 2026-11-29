#!/usr/bin/env python3
"""Generate the ThirdPartyNotices.txt file that ships inside ComfyPortal.app.

Run it from the project root before a release, after Xcode has resolved packages:

    python3 Scripts/release/generate_third_party_notices.py

It collects the license and NOTICE files of every resolved Swift package, adds the
WebKit and network-blocking-rules notices, and appends the full GPL and LGPL texts.
Pass --checkouts to use a specific SourcePackages/checkouts directory.
"""

import argparse
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
LICENSES_DIR = ROOT / "Scripts" / "release" / "licenses"
OUTPUT = ROOT / "ComfyPortalMacOS" / "Views" / "Settings" / "Updates" / "ThirdPartyNotices.txt"

PUBLIC_REPO = "https://github.com/AryanRogye/ComfyPortalPublic"
WEBKIT_FORK = "https://github.com/AryanRogye/ComfyWebKit"

# Packages that are our own code, or that only run at build time and are not shipped.
SKIPPED_PACKAGES = {"Deinit", "LocalShortcuts", "swift-syntax"}

HEADER = f"""ComfyPortal Third-Party Notices
===============================

ComfyPortal is distributed under its own terms. It includes the third-party
components listed below, each distributed under its own license. Nothing in
those licenses applies to the rest of ComfyPortal.


1. Network Blocking Rules (GPL-3.0)
-----------------------------------

The file NetworkBlockingRules.json bundled with ComfyPortal is derived from:

  - uBlock Origin Lite rulesets  https://github.com/uBlockOrigin/uBOL-home
  - uBlock filters               https://github.com/uBlockOrigin/uAssets
  - EasyList and EasyPrivacy     https://easylist.to
  - Peter Lowe's Ad and tracking server list  https://pgl.yoyo.org/adservers/
  - Malicious URL Blocklist      https://gitlab.com/malware-filter/urlhaus-filter

NetworkBlockingRules.json is licensed under the GNU General Public License,
version 3 (full text in section 4). It is a separate data file that ComfyPortal
loads at runtime. The filter lists, the generated rules, and the scripts that
convert them are available at:

  {PUBLIC_REPO}/tree/main/NetworkBlockingRules


2. WebKit (LGPL-2.0, LGPL-2.1, BSD)
-----------------------------------

ComfyPortal bundles a modified build of WebKit. Parts of WebKit, including
WebCore and JavaScriptCore, are licensed under the GNU Library General Public
License version 2 and the GNU Lesser General Public License version 2.1 (full
texts in section 4). Other parts are under BSD-style licenses (below). The
source code of the modified WebKit is available at:

  {WEBKIT_FORK}

The WebKit frameworks are separate libraries inside the app bundle and can be
replaced with a compatible build.

"""


def find_latest_checkouts() -> Path | None:
    """Newest Xcode SourcePackages/checkouts directory for this project."""
    derived_data = Path.home() / "Library" / "Developer" / "Xcode" / "DerivedData"
    candidates = list(derived_data.glob("ComfyPortal-*/SourcePackages/checkouts"))
    if not candidates:
        return None
    return max(candidates, key=lambda path: path.stat().st_mtime)


def first_matching_file(directory: Path, prefixes: tuple[str, ...]) -> Path | None:
    """Example: prefixes ("license", "copying") matches LICENSE.txt or COPYING."""
    for child in sorted(directory.iterdir()):
        if child.is_file() and child.name.lower().startswith(prefixes):
            return child
    return None


def package_notices(checkouts: Path) -> str:
    sections = []
    for package in sorted(checkouts.iterdir(), key=lambda path: path.name.lower()):
        if not package.is_dir() or package.name in SKIPPED_PACKAGES:
            continue

        license_file = first_matching_file(package, ("license", "licence", "copying"))
        if license_file is None:
            print(f"warning: no license file in {package.name}", file=sys.stderr)
            continue

        text = f"--- {package.name} ---\n\n{license_file.read_text(errors='replace').strip()}\n"
        notice_file = first_matching_file(package, ("notice",))
        if notice_file is not None:
            text += f"\n{notice_file.read_text(errors='replace').strip()}\n"
        sections.append(text)

    return "\n\n".join(sections)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--checkouts", type=Path, help="SourcePackages/checkouts directory")
    args = parser.parse_args()

    checkouts = args.checkouts or find_latest_checkouts()
    if checkouts is None or not checkouts.is_dir():
        sys.exit("error: no SourcePackages/checkouts found; resolve packages in Xcode or pass --checkouts")

    parts = [
        HEADER,
        "WebKit BSD license (Apple Inc.):\n\n" + (LICENSES_DIR / "WebKit-BSD.txt").read_text().strip(),
        "\n\n3. Swift Packages\n-----------------\n",
        package_notices(checkouts),
        "\n\n4. License Texts\n----------------\n",
        "--- GNU General Public License, version 3 ---\n\n" + (LICENSES_DIR / "GPL-3.0.txt").read_text().strip(),
        "--- GNU Lesser General Public License, version 2.1 ---\n\n" + (LICENSES_DIR / "LGPL-2.1.txt").read_text().strip(),
        "--- GNU Library General Public License, version 2 ---\n\n" + (LICENSES_DIR / "LGPL-2.0.txt").read_text().strip(),
    ]

    OUTPUT.write_text("\n\n".join(parts) + "\n")
    print(f"Wrote {OUTPUT.relative_to(ROOT)} using {checkouts}")


if __name__ == "__main__":
    main()
