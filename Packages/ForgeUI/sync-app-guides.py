#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Copies forge's guide content (design/app-guides/: tips, walkthroughs, help pages) into
ForgeUI, which ships it with the app (forge D-49), and puts every piece of its text in
ForgeUI's String Catalog under its key, with the English default.

    Packages/ForgeUI/sync-app-guides.py [path/to/forge]           copy and update the catalog
    Packages/ForgeUI/sync-app-guides.py --check [path/to/forge]   exit 1 if either differs

The default forge is ../forge beside this repo. The copies are committed, so builds never need
forge; Content/SOURCE names the forge commit that last changed design/app-guides. CI runs
--check against forge at that commit. The examples/ folder isn't copied: it's for the
framework's previews and tests.
"""
import json
import pathlib
import shutil
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
CONTENT = HERE / "Sources/ForgeUI/Content"
COPY = CONTENT / "AppGuides"
CATALOG = HERE / "Sources/ForgeUI/Resources/Localizable.xcstrings"
COMMENT = "App guides content from forge design/app-guides (sync-app-guides.py)"


def source_files(guides: pathlib.Path) -> dict[str, bytes]:
    files = {p.name: p.read_bytes() for p in sorted(guides.glob("*.json"))}
    files.update({f"help/{p.name}": p.read_bytes() for p in sorted((guides / "help").glob("*.md"))})
    return files


def copied_files() -> dict[str, bytes]:
    if not COPY.exists():
        return {}
    return {str(p.relative_to(COPY)): p.read_bytes() for p in sorted(COPY.rglob("*")) if p.is_file()}


def texts(entry: dict) -> list[dict]:
    """Every GuideText in an entry, as GuideEntry.texts lists them."""
    found = [entry["title"]] + [entry[k] for k in ("message", "finishEarly", "outro", "footer") if k in entry]
    found += [a["title"] for a in entry.get("actions", [])]
    for step in entry.get("steps", []):
        found += [step["title"], step["message"]] + [step[k] for k in ("badge", "next", "footer") if k in step]
        for row in step.get("rows", []):
            found += [row["title"], row["message"]]
        for choice in step.get("choices", []):
            found += [choice["title"]] + ([choice["message"]] if "message" in choice else [])
    return found


def strings(files: dict[str, bytes]) -> dict[str, str]:
    """Key to English default, for every text in the entries. A key used twice must keep
    one English text."""
    result: dict[str, str] = {}
    for name, data in files.items():
        if not name.endswith(".json"):
            continue
        for text in texts(json.loads(data)):
            key, default = text["key"], text["default"]
            if result.get(key, default) != default:
                sys.exit(f"{name}: {key} has two English texts: {result[key]!r} and {default!r}")
            result[key] = default
    return result


def updated_catalog(catalog: dict, wanted: dict[str, str]) -> dict:
    """The catalog with exactly these guides strings: other strings are left alone."""
    entries = {k: v for k, v in catalog["strings"].items() if not k.startswith("guides.")}
    for key, default in wanted.items():
        entry = dict(catalog["strings"].get(key, {}))
        entry["comment"] = COMMENT
        entry["extractionState"] = "manual"
        localizations = dict(entry.get("localizations", {}))
        localizations["en"] = {"stringUnit": {"state": "translated", "value": default}}
        entry["localizations"] = localizations
        entries[key] = entry
    return {**catalog, "strings": dict(sorted(entries.items(), key=lambda kv: kv[0].lower()))}


def dump(catalog: dict) -> str:
    # Xcode's own formatting: two-space indent, " : " separators.
    return json.dumps(catalog, indent=2, ensure_ascii=False, separators=(",", " : ")) + "\n"


def main() -> None:
    args = sys.argv[1:]
    check = "--check" in args
    args = [a for a in args if a != "--check"]
    forge = pathlib.Path(args[0]) if args else HERE.parents[2] / "forge"
    guides = forge / "design/app-guides"
    if not guides.is_dir():
        sys.exit(f"No design/app-guides in {forge}")

    files = source_files(guides)
    catalog = json.loads(CATALOG.read_text())
    wanted = strings(files)

    if check:
        problems = []
        copied = copied_files()
        for name in sorted(set(files) | set(copied)):
            if files.get(name) != copied.get(name):
                problems.append(f"Content/AppGuides/{name} differs from forge")
        have = {k: v.get("localizations", {}).get("en", {}).get("stringUnit", {}).get("value")
                for k, v in catalog["strings"].items() if k.startswith("guides.")}
        if have != wanted:
            problems.append("Localizable.xcstrings doesn't match the guides strings")
        if problems:
            print("\n".join(problems))
            sys.exit("Run Packages/ForgeUI/sync-app-guides.py after committing the content in forge.")
        print(f"App guides match forge ({len(files)} files)")
        return

    shutil.rmtree(COPY, ignore_errors=True)
    for name, data in files.items():
        (COPY / name).parent.mkdir(parents=True, exist_ok=True)
        (COPY / name).write_bytes(data)
    CATALOG.write_text(dump(updated_catalog(catalog, wanted)))
    commit = subprocess.run(["git", "-C", str(forge), "log", "-1", "--format=%H", "--", "design/app-guides"],
                            capture_output=True, text=True).stdout.strip() or "unknown"
    (CONTENT / "SOURCE").write_text(f"forge {commit}\n")
    print(f"Copied forge {commit} into {COPY}")


if __name__ == "__main__":
    main()
