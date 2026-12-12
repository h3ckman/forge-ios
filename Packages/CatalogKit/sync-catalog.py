#!/usr/bin/env python3
# SPDX-License-Identifier: MPL-2.0
"""Copies forge's catalogue content (catalog/*.json: the Featured list, the Originals, the
shared categories; forge D-33) into CatalogKit, which ships it with the app, and the shared
catalogue item's examples (spec/examples/catalog-item/, forge D-29) into CatalogKit's tests.

    Packages/CatalogKit/sync-catalog.py [path/to/forge]           copy
    Packages/CatalogKit/sync-catalog.py --check [path/to/forge]   exit 1 if a copy differs

The default forge is ../forge beside this repo. The copies are committed, so builds never need
forge; Content/SOURCE names the forge commit that last changed them. CI runs --check against
forge at that commit. Featured and Originals are in format 2 of the lists: their items are
shared catalogue items (forge spec/catalog-item.schema.json), which `CatalogItem` decodes.
"""
import pathlib
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
CONTENT = HERE / "Sources/CatalogKit/Content"
EXAMPLES = HERE / "Tests/CatalogKitTests/Fixtures/spec/catalog-item"
FILES = ["featured.json", "originals.json", "categories.json", "content-filter.json"]
# What forge paths the copies come from, for SOURCE.
WATCHED = ["catalog", "spec/examples/catalog-item"]


def pairs(forge: pathlib.Path) -> list[tuple[pathlib.Path, pathlib.Path]]:
    """(forge file, copy) for everything this script keeps in step."""
    out = [(forge / "catalog" / n, CONTENT / n) for n in FILES]
    out += [(f, EXAMPLES / f.name) for f in sorted((forge / "spec/examples/catalog-item").glob("*.json"))]
    return out


def main() -> int:
    args = [a for a in sys.argv[1:] if a != "--check"]
    check = "--check" in sys.argv[1:]
    forge = pathlib.Path(args[0]) if args else HERE.parents[2] / "forge"
    if not (forge / "catalog").is_dir() or not (forge / "spec/examples/catalog-item").is_dir():
        print(f"No catalog/ or spec/examples/catalog-item/ in {forge}", file=sys.stderr)
        return 2
    wanted = pairs(forge)
    stale = sorted(set(EXAMPLES.glob("*.json")) - {copy for _, copy in wanted}) if EXAMPLES.is_dir() else []
    differs = [copy for src, copy in wanted if not copy.exists() or copy.read_bytes() != src.read_bytes()]
    if check:
        for copy in differs:
            print(f"::error::{copy.relative_to(HERE)} differs from forge; run sync-catalog.py", file=sys.stderr)
        for copy in stale:
            print(f"::error::{copy.relative_to(HERE)} is gone from forge; run sync-catalog.py", file=sys.stderr)
        return 1 if differs or stale else 0
    CONTENT.mkdir(parents=True, exist_ok=True)
    EXAMPLES.mkdir(parents=True, exist_ok=True)
    for src, copy in wanted:
        copy.write_bytes(src.read_bytes())
    for copy in stale:
        copy.unlink()
    commit = subprocess.run(["git", "-C", str(forge), "log", "-1", "--format=%H", "--", *WATCHED],
                            capture_output=True, text=True).stdout.strip()
    dirty = subprocess.run(["git", "-C", str(forge), "status", "--porcelain", "--", *WATCHED],
                           capture_output=True, text=True).stdout.strip()
    if not commit or dirty:
        print("warning: forge catalog/ or spec/examples/catalog-item/ has uncommitted changes; commit them there and sync again so SOURCE names it",
              file=sys.stderr)
    (CONTENT / "SOURCE").write_text(f"forge {commit or 'uncommitted'}\n")
    print(f"Copied {len(wanted)} file(s) from {forge} ({commit[:12] or 'uncommitted'})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
