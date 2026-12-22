#!/usr/bin/env python3
"""
Fail if the store listing would be refused: text over Google Play's limits, or no
release notes for the version being built.

    python3 tools/check_listing.py
"""

import pathlib
import re
import struct
import sys

REPO = pathlib.Path(__file__).resolve().parents[1]
METADATA = REPO / "fastlane" / "metadata" / "android"
LIMITS = {"title.txt": 30, "short_description.txt": 80, "full_description.txt": 4000}
NOTES_LIMIT = 500
IMAGES = {"icon.png": (512, 512), "featureGraphic.png": (1024, 500)}


def main() -> int:
    problems = []
    gradle = (REPO / "app" / "build.gradle.kts").read_text(encoding="utf-8")
    code = re.search(r"versionCode = (\d+)", gradle)[1]

    for locale in sorted(p for p in METADATA.iterdir() if p.is_dir()):
        for name, limit in LIMITS.items():
            path = locale / name
            text = path.read_text(encoding="utf-8").strip() if path.exists() else ""
            print(f"{locale.name}/{name}: {len(text)} of {limit}")
            if not 0 < len(text) <= limit:
                problems.append(f"{locale.name}/{name} has {len(text)} characters; Play takes 1 to {limit}")
        if not (locale / "changelogs" / f"{code}.txt").exists():
            problems.append(f"{locale.name}/changelogs/{code}.txt is missing for versionCode {code}")
        for notes in sorted((locale / "changelogs").glob("*.txt")):
            size = len(notes.read_text(encoding="utf-8").strip())
            print(f"{locale.name}/changelogs/{notes.name}: {size} of {NOTES_LIMIT}")
            if not 0 < size <= NOTES_LIMIT:
                problems.append(f"{locale.name}/changelogs/{notes.name} has {size} characters; Play takes 1 to {NOTES_LIMIT}")
        for name, want in IMAGES.items():
            image = locale / "images" / name
            got = struct.unpack(">II", image.read_bytes()[16:24]) if image.exists() else None
            if got != want:
                problems.append(f"{locale.name}/images/{name} is {got}; Play wants {want}")

    for p in problems:
        print("PROBLEM:", p)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
