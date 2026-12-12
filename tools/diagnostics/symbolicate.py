#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Turn a Thingforge problem report's frames into function names (forge D-60).

    python3 tools/diagnostics/symbolicate.py REPORT.json [--dsyms DIR ...] [--release ios-v0.1.0]
                                             [--json OUT.json]

REPORT.json is a report someone sent from Settings > Help > Problem reports, or a raw
MetricKit payload. Frames are matched to dSYMs by binary UUID:
  --dsyms DIR     dSYM folders or zips to search (an Xcode archive's dSYMs folder, say);
  --release TAG   download that tester release's dSYMs asset with gh (tester-release.yml
                  attaches Thingforge-<version>-<build>-dSYMs.zip to every ios-v release);
  neither         the release named by the report's version, ios-v<version>.
Each frame of ours becomes `atos -o <DWARF> -arch <arch> <__TEXT vmaddr + offset>`. Apple's
frames stay as binary + offset: their symbols aren't in our dSYMs (Xcode's Organizer
symbolicates those). Needs macOS (atos, dwarfdump, otool).

--json writes the report back with a `symbolicated` list beside it, which report_issue.py
reads to group reports by function names across builds.
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import reports  # noqa: E402

REPO = "h3ckman/forge-ios"


def run(*args: str) -> str:
    return subprocess.run(args, check=True, capture_output=True, text=True).stdout


def find_dwarf_files(roots: list[Path]) -> list[Path]:
    files = []
    for root in roots:
        if root.is_file() and root.suffix == ".zip":
            out = Path(tempfile.mkdtemp(prefix="dsyms-"))
            with zipfile.ZipFile(root) as z:
                z.extractall(out)
            root = out
        for dsym in [root] if root.suffix == ".dSYM" else root.rglob("*.dSYM"):
            files += [p for p in (dsym / "Contents/Resources/DWARF").glob("*") if p.is_file()]
    return files


def index_dsyms(files: list[Path]) -> dict[str, tuple[Path, str]]:
    """UUID (upper case) → (DWARF file, arch), from `dwarfdump --uuid`."""
    index = {}
    for f in files:
        for line in run("dwarfdump", "--uuid", str(f)).splitlines():
            m = re.match(r"UUID: ([0-9A-F-]{36}) \(([^)]+)\)", line.strip())
            if m:
                index[m.group(1).upper()] = (f, m.group(2))
    return index


def text_vmaddr(dwarf: Path, arch: str) -> int:
    """The __TEXT segment's vmaddr: 0x100000000 for an executable, 0 for most frameworks."""
    out = run("otool", "-arch", arch, "-l", str(dwarf))
    lines = out.splitlines()
    for i, line in enumerate(lines):
        if line.strip() == "segname __TEXT":
            for nxt in lines[i + 1:i + 4]:
                m = re.match(r"\s*vmaddr (0x[0-9a-f]+)", nxt)
                if m:
                    return int(m.group(1), 16)
    return 0


def atos(dwarf: Path, arch: str, addresses: list[int]) -> list[str]:
    out = run("atos", "-o", str(dwarf), "-arch", arch, *[hex(a) for a in addresses])
    return out.splitlines()


def download_release(tag: str, repo: str) -> list[Path]:
    folder = Path(tempfile.mkdtemp(prefix="release-"))
    subprocess.run(["gh", "release", "download", tag, "-R", repo, "-p", "*dSYMs*.zip", "-D", str(folder)], check=True)
    return sorted(folder.glob("*.zip"))


def symbolicate(report: reports.Report, index: dict[str, tuple[Path, str]]) -> list[dict]:
    d = report.diagnostic
    frames = d.top_frames()
    rows = [{"index": i, "binaryName": f.name, "binaryUUID": f.uuid, "offset": f.offset(d.quirk), "symbol": None}
            for i, f in enumerate(frames)]
    by_binary: dict[str, list[dict]] = {}
    for row in rows:
        if row["binaryUUID"] in index and row["offset"] is not None:
            by_binary.setdefault(row["binaryUUID"], []).append(row)
    for uuid, group in by_binary.items():
        dwarf, arch = index[uuid]
        base = text_vmaddr(dwarf, arch)
        for row, symbol in zip(group, atos(dwarf, arch, [base + r["offset"] for r in group])):
            row["symbol"] = None if symbol.startswith("0x") else symbol
    return rows


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("report")
    ap.add_argument("--dsyms", action="append", default=[], type=Path)
    ap.add_argument("--release")
    ap.add_argument("--repo", default=REPO)
    ap.add_argument("--json", type=Path, help="write the report with its symbolicated frames here")
    args = ap.parse_args()

    if not shutil.which("atos"):
        sys.exit("symbolicate.py needs macOS with Xcode's command line tools (atos, dwarfdump, otool).")
    found = reports.load(args.report)
    if not found:
        sys.exit(f"{args.report}: no diagnostics in it")

    roots = list(args.dsyms)
    if not roots:
        tag = args.release or (f"ios-v{found[0].app_version}" if found[0].app_version else None)
        if not tag:
            sys.exit("The report names no version: pass --dsyms or --release.")
        roots = download_release(tag, args.repo)
    index = index_dsyms(find_dwarf_files(roots))

    results = []
    for r in found:
        rows = symbolicate(r, index)
        print(f"{r.summary}\nsignature {r.diagnostic.signature()}  {r.app_version or '?'} ({r.app_build or '?'})")
        for row in rows:
            off = hex(row["offset"]) if row["offset"] is not None else "?"
            print(f"{row['index']:>3}  {(row['binaryName'] or '?'):<24} +{off:<10} {row['symbol'] or ''}")
        print()
        results.append(rows)
    if not any(row["symbol"] for rows in results for row in rows):
        print("No frame matched a dSYM: check the build's dSYMs are the ones given.", file=sys.stderr)

    if args.json:
        data = json.loads(Path(args.report).read_text())
        if isinstance(data, dict) and "diagnostic" in data:
            data["symbolicated"] = results[0]
        else:
            data = {"payload": data, "symbolicated": results}
        args.json.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
