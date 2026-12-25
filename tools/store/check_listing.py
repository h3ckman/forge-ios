#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Checks docs/store/listing.md against App Store Connect's limits, that every license its
content-rights paragraph names is backed by a row of a third-party.json (forge D-73), and that the
privacy page is generated from the current policy.

    python3 tools/store/check_listing.py

The table under the paragraph says which rows back each claim: `<repo>:<row id>`, or
`<repo>:<kind>/*` for every row of a kind; "our own" for what Thingforge made. The app's rows are in
its own list; SlicerKit's and Sampo3D's are read from the package checkouts Xcode resolved under
.build/, at the revision Package.resolved pins. Without them it fails, naming the command.
"""
import json
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/docs-check"))
from checks import licenses  # noqa: E402  (the kit's SPDX expressions and license table)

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


# How the paragraph writes a license that isn't its SPDX id.
WRITTEN = {"SIL Open Font License 1.1": "OFL-1.1", "AGPL-3.0": "AGPL-3.0-only", "GPL-3.0": "GPL-3.0-only",
           "CC BY-NC-SA 4.0": "CC-BY-NC-SA-4.0", "CC BY 4.0": "CC-BY-4.0"}
NAMES = WRITTEN | {spdx: spdx for spdx in licenses.table.LICENSES}
# Longest first, so AGPL-3.0-only isn't read as AGPL-3.0, nor AGPL-3.0 as GPL-3.0.
NAMED = re.compile(r"(?<![\w-])(" + "|".join(sorted(map(re.escape, NAMES), key=len, reverse=True)) + r")(?![\w-])")
OUR_OWN = "our own"
RESOLVE = "xcodebuild -resolvePackageDependencies -project Forge.xcodeproj -scheme Forge -derivedDataPath .build/dd"


def load_lists(root: pathlib.Path) -> tuple[dict[str, list[dict]], list[str]]:
    """Each repo's rows by its name in lowercase, the app's and its includes', and what couldn't be read."""
    own = json.loads((root / "third-party.json").read_text(encoding="utf-8"))
    lists = {own["repo"].split("/")[1].lower(): own["components"]}
    problems = []
    for include in own.get("includes", []):
        name = include["name"].lower()
        pins = json.loads((root / include["pin"]).read_text(encoding="utf-8"))["pins"]
        revision = next((pin["state"]["revision"] for pin in pins if pin["identity"] == name), None)
        checkout = next((folder for folder in sorted(root.glob(".build/*/SourcePackages/checkouts/*"))
                         if folder.name.lower() == name and head(folder) == revision), None)
        if checkout is None:
            problems.append(f"{include['name']} {include['version']} isn't resolved under .build/: run `{RESOLVE}`")
        elif not (checkout / "third-party.json").is_file():
            problems.append(f"{include['name']} {include['version']} has no third-party.json: pin a release that has one")
        else:
            lists[name] = json.loads((checkout / "third-party.json").read_text(encoding="utf-8"))["components"]
    return lists, problems


def head(checkout: pathlib.Path) -> str | None:
    """The commit a package checkout is at; None when the folder isn't a checkout."""
    out = subprocess.run(["git", "-C", str(checkout), "rev-parse", "HEAD"], capture_output=True, text=True)
    return out.stdout.strip() if out.returncode == 0 else None


def rows_named(reference: str, lists: dict[str, list[dict]]) -> list[dict]:
    """The rows a table cell's reference names that reach people."""
    repo, _, name = reference.partition(":")
    kind = name.removesuffix("/*") if name.endswith("/*") else None
    return [row for row in lists.get(repo, []) if row["use"] in ("shipped", "downloaded")
            and (row["kind"] == kind if kind else row["id"] == name)]


def content_rights_problems(listing: str, lists: dict[str, list[dict]]) -> list[str]:
    """What the content-rights paragraph claims that no row backs."""
    section = re.search(r"^\*\*Content rights:\*\*(.*?)(?=^## )", listing + "\n## ", re.S | re.M)
    paragraph = section and re.search(r"^```\n(.*?)\n```$", section.group(1), re.S | re.M)
    if not paragraph:
        return ["Content rights: no paragraph in a fenced block"]
    claims = re.findall(r"^\| (.+?) \| (.+?) \|$", section.group(1)[paragraph.end():], re.M)
    claims = [claim for claim in claims if claim != ("Claim", "Backed by")]
    if not claims:
        return ["Content rights: no table of claims under the paragraph"]
    problems, rest = [], paragraph.group(1)
    for words, backing in claims:
        if words not in paragraph.group(1):
            problems.append(f"Content rights: the paragraph doesn't say {words!r}")
            continue
        rest = rest.replace(words, " ")
        if backing == OUR_OWN:
            continue
        named = {NAMES[match] for match in NAMED.findall(words)}
        held = set()
        for reference in re.findall(r"`([^`]+)`", backing) or [backing]:
            rows = rows_named(reference, lists)
            if not rows:
                problems.append(f"Content rights: {words!r} is backed by {reference}, and no shipped or downloaded row is that")
            for row in rows:
                held |= licenses.parse_expression(row["license"])
        if held and named != held:
            problems.append(f"Content rights: {words!r} names {', '.join(sorted(named)) or 'no license'}; "
                            f"its rows say {', '.join(sorted(held))}")
    problems += [f"Content rights: {name} is named outside every claim in the table" for name in NAMED.findall(rest)]
    return problems


def main() -> int:
    lists, problems = load_lists(ROOT)
    problems += content_rights_problems(LISTING, lists)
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
