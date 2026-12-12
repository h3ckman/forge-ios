#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Checks docs/store/listing.md against App Store Connect's limits, and that the privacy page
is generated from the current policy.

    python3 tools/store/check_listing.py
"""
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
LISTING = (ROOT / "docs/store/listing.md").read_text(encoding="utf-8")

# Fenced blocks under these headings, and their limits in characters.
FENCED = {"Promotional text": 170, "Description": 4000, "Keywords": 100}
# Table rows "| Name (30) | `…` |".
TABLE = {"Name": 30, "Subtitle": 30}


def fenced(heading: str) -> str:
    match = re.search(r"^### " + re.escape(heading) + r".*?\n```\n(.*?)\n```", LISTING, re.S | re.M)
    if not match:
        sys.exit(f"listing.md: no block under '### {heading}'")
    return match.group(1)


def main() -> int:
    problems = []
    for heading, limit in FENCED.items():
        text = fenced(heading)
        print(f"{heading}: {len(text)}/{limit}")
        if len(text) > limit:
            problems.append(f"{heading} is {len(text)} characters, over {limit}")
    keywords = fenced("Keywords")
    if ", " in keywords:
        problems.append("Keywords: no spaces after commas (they count)")
    for field, limit in TABLE.items():
        match = re.search(r"^\| " + field + r" \(\d+\) \| `([^`]*)` \|", LISTING, re.M)
        if not match:
            problems.append(f"no '{field}' row")
            continue
        print(f"{field}: {len(match.group(1))}/{limit}")
        if len(match.group(1)) > limit:
            problems.append(f"{field} is over {limit}")
    page = subprocess.run([sys.executable, str(ROOT / "tools/store/privacy_page.py"), "--check"])
    if page.returncode:
        problems.append("the privacy page is out of date")
    for problem in problems:
        print("✗", problem, file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
