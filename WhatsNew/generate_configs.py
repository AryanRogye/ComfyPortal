#!/usr/bin/env python3
"""Generate the release configs bundled by ComfyPortal."""

import argparse
import json
from pathlib import Path
import re


NOTES = Path(__file__).resolve().parent
OUTPUT = NOTES / "ReleaseNotes"
BULLET = re.compile(r"- \*\*(.+?)\*\*\s+(.+)")


def parse_release(path):
    """Read the heading, optional intro, and labeled bullets from a release note."""
    lines = path.read_text(encoding="utf-8").splitlines()
    if not lines or not lines[0].startswith("# ") or not lines[0][2:].strip():
        raise ValueError(f"{path.name}:1: expected a release title")

    release = {"title": lines[0][2:].strip(), "sections": []}
    intro = []
    section = None
    for number, raw_line in enumerate(lines[1:], start=2):
        line = raw_line.strip()
        if not line:
            continue

        if re.fullmatch(r"#{2,3} .+", line):
            if section is not None and not section["entries"]:
                raise ValueError(f"{path.name}:{number}: previous section has no entries")
            section = {"heading": line.split(" ", 1)[1], "entries": []}
            release["sections"].append(section)
        elif match := BULLET.fullmatch(line):
            if section is None:
                section = {"entries": []}
                release["sections"].append(section)
            label, description = match.groups()
            parts = description.split("**")
            if len(parts) % 2 == 0:
                raise ValueError(f"{path.name}:{number}: unclosed bold text")
            section["entries"].append({
                "title": label.rstrip(":"),
                "description": [
                    {"text": part, "bold": index % 2 == 1}
                    for index, part in enumerate(parts) if part
                ],
            })
        elif section is None and not line.startswith(("#", "-")):
            intro.append(line)
        else:
            raise ValueError(f"{path.name}:{number}: expected a section heading or labeled bullet")

    if section is None or not section["entries"]:
        raise ValueError(f"{path.name}: expected at least one bullet in every section")
    if intro:
        release["intro"] = " ".join(intro)
    return release


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="check that configs are up to date")
    args = parser.parse_args()

    try:
        configs = {
            OUTPUT / f"{path.stem}.json":
                json.dumps(parse_release(path), ensure_ascii=False, indent=2) + "\n"
            for path in sorted(NOTES.glob("*.md"))
        }
    except (OSError, ValueError) as error:
        parser.exit(1, f"{error}\n")

    stale = set(OUTPUT.glob("*.json")) - configs.keys()
    if args.check:
        stale.update(
            path for path, content in configs.items()
            if not path.is_file() or path.read_text(encoding="utf-8") != content
        )
        if stale:
            parser.exit(1, "Regenerate release configs: " + ", ".join(p.name for p in sorted(stale)) + "\n")
        return

    OUTPUT.mkdir(exist_ok=True)
    for path, content in configs.items():
        if not path.is_file() or path.read_text(encoding="utf-8") != content:
            path.write_text(content, encoding="utf-8")
    for path in stale:
        path.unlink()


if __name__ == "__main__":
    main()
