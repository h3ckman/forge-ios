#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""File a received problem report as a GitHub issue, one issue per problem (forge D-60).

    python3 tools/diagnostics/report_issue.py REPORT.json [--symbolicated SYM.json] [--apply]

Finds the issue for the report's signature and comments on it with this occurrence, or opens
a new `type:bug` issue through forge's track.py (D-37), with the summary, the context and the
top frames, and the raw report folded away. Without --apply it prints what it would do.

The signature: once symbolicate.py has named the frames (--symbolicated), the top function
names in Thingforge's own binaries, which stay the same from build to build (`sym-…`);
otherwise the app's own signature (binary UUID + offset), which changes with every build.
Each issue carries both in hidden markers, so a later symbolicated report finds an issue that
was opened from an unsymbolicated one of the same build.

Only reports people chose to send reach this script; nothing in the app sends one by itself.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import reports  # noqa: E402

REPO = "h3ckman/forge-ios"
PARENT = "forge#50"  # Thingforge public beta on TestFlight
MARK = "problem-report-signature"


def symbol_signature(report: reports.Report, rows: list[dict]) -> str | None:
    """`sym-` + FNV-1a of the kind, the crash ending and the top five named frames of ours."""
    own = {b.get("uuid", "").upper() for b in report.context.get("ownBinaries") or []}
    if report.context.get("appBinaryUUID"):
        own.add(report.context["appBinaryUUID"].upper())
    names = []
    for row in rows:
        if row.get("symbol") and (not own or (row.get("binaryUUID") or "").upper() in own):
            # "Foo.bar() (in Forge) (File.swift:12)" → "Foo.bar() (in Forge)": lines move between builds.
            names.append(re.sub(r"\s*\([^()]*:\d+\)\s*$", "", row["symbol"]).strip())
    if not names:
        return None
    basis = report.diagnostic.signature_basis().split("|")
    head = [p for p in basis if not re.search(r"\+(0x[0-9a-f]+|\?)$", p)]
    return "sym-" + reports.fnv1a64("|".join(head + names[: reports.FRAME_COUNT]))


def gh(*args: str) -> str:
    return subprocess.run(["gh", *args], check=True, capture_output=True, text=True).stdout


def find_issue(repo: str, signatures: list[str]) -> dict | None:
    for sig in signatures:
        out = gh("issue", "list", "-R", repo, "--state", "all", "--limit", "5", "--json", "number,title,state,url",
                 "--search", f'"{MARK}: {sig}" in:body')
        found = json.loads(out or "[]")
        if found:
            return found[0]
    return None


def occurrence(report: reports.Report) -> str:
    c = report.context
    cells = [report.occurred_at or "?", f"{report.app_version or '?'} ({report.app_build or '?'})",
             report.diagnostic.meta.get("deviceType") or c.get("deviceModel") or "?",
             report.diagnostic.os_version or c.get("osVersion") or "?",
             c.get("screen") or "?", c.get("connector") or "?"]
    return "| " + " | ".join(str(x) for x in cells) + " |"


def frames_block(report: reports.Report, rows: list[dict] | None) -> str:
    lines = []
    d = report.diagnostic
    for i, f in enumerate(d.top_frames()[:15]):
        off = f.offset(d.quirk)
        symbol = rows[i].get("symbol") if rows and i < len(rows) else None
        lines.append(f"{i:>3}  {(f.name or '?'):<24} +{hex(off) if off is not None else '?':<10} {symbol or ''}".rstrip())
    return "```\n" + "\n".join(lines) + "\n```"


def body(report: reports.Report, signatures: list[str], rows: list[dict] | None, raw: str) -> str:
    d = report.diagnostic
    meta = d.meta
    details = []
    if d.kind == "crash":
        details.append(f"- Exception type {meta.get('exceptionType')}, signal {meta.get('signal')}, {meta.get('terminationReason') or ''}".rstrip(", "))
        reason = meta.get("exceptionReason")
        if isinstance(reason, dict):
            details.append(f"- {reason.get('exceptionName')}: {reason.get('composedMessage')}")
    for key in ("hangDuration", "launchDuration", "totalCPUTime", "writesCaused"):
        if meta.get(key):
            details.append(f"- {key}: {meta[key]}")
    switches = ", ".join(f"{k}={'on' if v else 'off'}" for k, v in sorted((report.context.get("switches") or {}).items()))
    markers = "\n".join(f"<!-- {MARK}: {s} -->" for s in signatures)
    return f"""{markers}
**What:** {report.summary} ({d.kind}), from a problem report someone sent from Settings › Help › Problem reports (forge D-60).

{chr(10).join(details)}

**Seen**

| When | Version | Device | System | Screen | Connector |
|---|---|---|---|---|---|
{occurrence(report)}

**Top frames** ({'symbolicated' if rows else 'not symbolicated: run tools/diagnostics/symbolicate.py'})

{frames_block(report, rows)}

Signature: {' · '.join(f'`{s}`' for s in signatures)}. Demo mode: {'on' if report.context.get('demoMode') else 'off'}. Switches: {switches or '–'}.

**Done when:** the cause is fixed and the signature stops appearing in new builds.

<details><summary>Raw report</summary>

```json
{raw}
```
</details>
"""


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("report")
    ap.add_argument("--symbolicated", type=Path, help="symbolicate.py --json output for this report")
    ap.add_argument("--repo", default=REPO)
    ap.add_argument("--track", default=os.environ.get("FORGE_TRACK", str(Path.home() / "Development/forge/tools/github/track.py")))
    ap.add_argument("--apply", action="store_true", help="open or comment; without it, only print")
    args = ap.parse_args()

    found = reports.load(args.report)
    if len(found) != 1:
        sys.exit(f"{args.report}: expected one problem report, found {len(found)} diagnostics (send each on its own)")
    report = found[0]
    rows = None
    if args.symbolicated:
        sym = json.loads(args.symbolicated.read_text())
        rows = sym.get("symbolicated")
        if rows and isinstance(rows[0], list):
            rows = rows[0]
    signatures = [s for s in [symbol_signature(report, rows) if rows else None, report.diagnostic.signature()] if s]
    app_sig = (report.data.get("signature") or {}).get("value")
    if app_sig and app_sig != report.diagnostic.signature():
        print(f"warning: the app's signature {app_sig} differs from this script's {report.diagnostic.signature()}", file=sys.stderr)

    raw = json.dumps(report.diagnostic.raw, indent=2, sort_keys=True)
    if len(raw) > 40_000:
        raw = raw[:40_000] + "\n…"
    existing = find_issue(args.repo, signatures)
    if existing:
        note = (f"Seen again ({' · '.join(signatures)}):\n\n| When | Version | Device | System | Screen | Connector |\n"
                f"|---|---|---|---|---|---|\n{occurrence(report)}")
        print(f"{'Commenting on' if args.apply else 'Would comment on'} {existing['url']} ({existing['state']})")
        if args.apply:
            gh("issue", "comment", str(existing["number"]), "-R", args.repo, "--body", note)
        else:
            print(note)
        return 0

    title = f"{report.summary} ({signatures[0]})"
    text = body(report, signatures, rows, raw)
    if not args.apply:
        print(f"Would open in {args.repo}: {title}\n\n{text}")
        return 0
    with tempfile.NamedTemporaryFile("w", suffix=".md", delete=False) as f:
        f.write(text)
    repo_name = args.repo.split("/")[-1]
    subprocess.run([sys.executable, args.track, "open", repo_name, title, "--type", "bug", "--parent", PARENT,
                    "--body-file", f.name], check=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
