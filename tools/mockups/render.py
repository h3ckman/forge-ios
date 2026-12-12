#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Render a round of mockups: every frame to PNG, and one JPEG contact sheet per flow.

    python3 tools/mockups/render.py <round folder> [--scale 2] [--frame-height 640] [--per-row 7]

Frames render with WebKit (tools/mockups/snapshot.swift), as Safari shows them. The PNGs go
to `renders/frames/`, which git ignores; the contact sheets go to `renders/<flow>.jpg` and are
committed, because pull requests can show images but not HTML (docs/mockups/README.md).

WebKit can't start inside Claude's sandbox: run this from a terminal tab.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("round", type=Path)
    parser.add_argument("--scale", type=float, default=2)
    parser.add_argument("--frame-height", type=int, default=480, help="height of each frame on a contact sheet, in pixels")
    parser.add_argument("--per-row", type=int, default=7)
    args = parser.parse_args()

    record = json.loads((args.round / "source.json").read_text())
    frames_dir = args.round / "renders" / "frames"
    frames_dir.mkdir(parents=True, exist_ok=True)

    jobs, sheets = [], []
    for flow in record["flows"]:
        entries = []
        for frame in flow["frames"]:
            page = args.round / frame["file"]
            png = frames_dir / (Path(frame["file"]).stem + ".png")
            jobs += [str(frame["width"]), str(frame["height"]), str(page), str(png)]
            entries += [frame["title"], str(png)]
        sheets.append((flow, entries))

    snapshot = subprocess.run(["swift", str(TOOLS / "snapshot.swift"), str(args.scale), *jobs])
    if snapshot.returncode != 0:
        print("render: some frames didn't render (see above)", file=sys.stderr)
        return 1
    for flow, entries in sheets:
        out = args.round / "renders" / f"{flow['flow']}.jpg"
        title = flow["title"].split("·", 1)[-1].strip()
        result = subprocess.run(["swift", str(TOOLS / "contact_sheet.swift"), str(out), title,
                                 str(args.frame_height), str(args.per_row), *entries])
        if result.returncode != 0:
            return 1
        print(f"{out} ({out.stat().st_size // 1024} KB)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
