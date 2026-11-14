#!/usr/bin/env python3
"""Open GitHub's release form using the newest WhatsNew version."""

import argparse
import re
import webbrowser
from pathlib import Path
from urllib.parse import urlencode


ROOT = Path(__file__).resolve().parents[2]
NOTES_DIR = ROOT / "WhatsNew"
RELEASE_URL = "https://github.com/AryanRogye/ComfyPortalPublic/releases/new"


def version_key(path: Path) -> tuple[int, ...]:
    if not re.fullmatch(r"\d+(?:\.\d+)*", path.stem):
        return ()
    return tuple(int(part) for part in path.stem.split("."))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--print-url", action="store_true", help="Print the URL without opening a browser")
    args = parser.parse_args()

    notes_files = [path for path in NOTES_DIR.glob("*.md") if version_key(path)]
    if not notes_files:
        parser.error(f"No versioned Markdown files found in {NOTES_DIR}")

    latest = max(notes_files, key=version_key)
    notes = latest.read_text(encoding="utf-8")
    heading = notes.splitlines()[0].removeprefix("# ").strip()
    if not heading or not notes.strip():
        parser.error(f"Release notes are empty or missing a heading: {latest}")

    url = f"{RELEASE_URL}?{urlencode({'tag': latest.stem, 'title': heading, 'body': notes})}"
    if args.print_url:
        print(url)
    else:
        webbrowser.open(url)
        print(f"Opened release form for {latest.name}. Review the fields before publishing.")


if __name__ == "__main__":
    main()
