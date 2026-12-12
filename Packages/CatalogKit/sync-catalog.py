#!/usr/bin/env python3
# SPDX-License-Identifier: MPL-2.0
"""Copies forge's catalogue content (catalog/*.json: the Featured list, the Originals, the
shared categories; forge D-33) into CatalogKit, which ships it with the app.

    Packages/CatalogKit/sync-catalog.py [path/to/forge]           copy
    Packages/CatalogKit/sync-catalog.py --check [path/to/forge]   exit 1 if the copy differs

The default forge is ../forge beside this repo. The copy is committed, so builds never need
forge; Content/SOURCE names the forge commit that last changed catalog/. CI runs --check
against forge at that commit.
"""
import pathlib
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
CONTENT = HERE / "Sources/CatalogKit/Content"
FILES = ["featured.json", "originals.json", "categories.json", "content-filter.json"]


def main() -> int:
    args = [a for a in sys.argv[1:] if a != "--check"]
    check = "--check" in sys.argv[1:]
    forge = pathlib.Path(args[0]) if args else HERE.parents[2] / "forge"
    catalog = forge / "catalog"
    if not catalog.is_dir():
        print(f"No catalog/ in {forge}", file=sys.stderr)
        return 2
    differs = [n for n in FILES if not (CONTENT / n).exists() or (CONTENT / n).read_bytes() != (catalog / n).read_bytes()]
    if check:
        for name in differs:
            print(f"::error::Content/{name} differs from forge catalog/{name}; run sync-catalog.py", file=sys.stderr)
        return 1 if differs else 0
    CONTENT.mkdir(parents=True, exist_ok=True)
    for name in FILES:
        (CONTENT / name).write_bytes((catalog / name).read_bytes())
    commit = subprocess.run(["git", "-C", str(forge), "log", "-1", "--format=%H", "--", "catalog"],
                            capture_output=True, text=True).stdout.strip()
    dirty = subprocess.run(["git", "-C", str(forge), "status", "--porcelain", "--", "catalog"],
                           capture_output=True, text=True).stdout.strip()
    if not commit or dirty:
        print("warning: forge catalog/ has uncommitted changes; commit them there and sync again so SOURCE names it",
              file=sys.stderr)
    (CONTENT / "SOURCE").write_text(f"forge {commit or 'uncommitted'}\n")
    print(f"Copied {', '.join(FILES)} from {forge} ({commit[:12] or 'uncommitted'})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
