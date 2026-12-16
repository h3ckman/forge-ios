#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Contact sheets of the Gallery and the app, for a design baseline report.

One sheet per Gallery section: each entry's default variant and state on iPhone in Light (the
System theme) and Dark, and on iPad in Light and Dark, with a second sheet at the largest text
size for the entries whose layout changes there. One sheet of the app's screens. Each frame is
labeled under it: entry, variant, class and appearance.

The pictures are the committed snapshot references, plus what the matrix doesn't commit, which
`ContactSheetRenderTests` draws into a folder first (see README.md). Those are marked "rendered
for the report, not a test reference". Needs ImageMagick 7 (`magick`).
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GALLERY_REFERENCES = ROOT / "Gallery/Tests/Snapshots"
APP_REFERENCES = ROOT / "App/Tests/Snapshots"
FONT = "/System/Library/Fonts/SFNS.ttf"
RENDERED_NOTE = "rendered for the report, not a test reference"

# (file suffix, column label); the committed matrix draws the first three.
COLUMNS = [
    ("iphone-light-system", "iPhone · Light (System theme)"),
    ("iphone-dark", "iPhone · Dark"),
    ("ipad-light", "iPad · Light"),
    ("ipad-dark", "iPad · Dark"),
]
ACCESSIBILITY = ("iphone-ax5", "iPhone · AX5 text")


def slug(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")


def branching_entries() -> set[str]:
    """Entries whose layout changes at the accessibility sizes: their own file or a kit piece
    they're built from checks `isAccessibilitySize` or swaps layouts."""
    pattern = re.compile(r"isAccessibilitySize|AnyLayout|ViewThatFits")
    kit_types: set[str] = set()
    for source in (ROOT / "Packages/ForgeUI/Sources").rglob("*.swift"):
        text = source.read_text()
        if pattern.search(text):
            kit_types.update(re.findall(r"(?:struct|enum|class) (\w+)", text))
    entries: set[str] = set()
    for source in (ROOT / "Gallery/Sources/Entries").rglob("*.swift"):
        text = source.read_text()
        for block in re.split(r"(?=GalleryEntry\()", text)[1:]:
            match = re.search(r'id: "([^"]+)"', block)
            if not match:
                continue
            built = re.search(r"builtFrom: \[(.*?)\]", block, re.S)
            names = set(re.findall(r"\b([A-Z]\w+)", built.group(1))) if built else set()
            if pattern.search(block) or names & kit_types:
                entries.add(match.group(1))
    return entries


def frame(picture: Path, label: str, out: Path, width: int) -> Path:
    """The picture scaled into a box `width` wide (twice that for iPad's wider windows) with its
    label under it."""
    box = f"{width * 2}x{width * 2}>" if "ipad" in picture.name else f"{width}x{width * 2}>"
    subprocess.run(
        ["magick", str(picture), "-resize", box, "-background", "white", "-gravity", "center",
         "-font", FONT, "-pointsize", "13", "-fill", "#3c3c43", f"label:{label}", "-append",
         "-bordercolor", "white", "-border", "8", str(out)],
        check=True,
    )
    return out


def sheet(frames: list[Path], title: str, columns: int, out: Path, quality: int) -> None:
    """Frames in rows of `columns`, under a title, as a JPEG."""
    rows = []
    work = out.with_suffix("")
    work.mkdir(parents=True, exist_ok=True)
    for start in range(0, len(frames), columns):
        row = work / f"row-{start // columns:03}.png"
        subprocess.run(["magick", *map(str, frames[start:start + columns]), "-gravity", "north", "-background", "white",
                        "+append", str(row)], check=True)
        rows.append(row)
    subprocess.run(
        ["magick", *map(str, rows), "-gravity", "west", "-background", "white", "-append", "+repage",
         "-gravity", "northwest", "-font", FONT, "-pointsize", "28", "-splice", "0x56", "-annotate", "+16+14", title,
         "-quality", str(quality), str(out)],
        check=True,
    )
    shutil.rmtree(work)


def picture_for(entry: dict, suffix: str, rendered: Path) -> tuple[Path | None, bool]:
    name = f"{entry['id']}--{entry['variant']}--{entry['state']}--{suffix}.png"
    if (GALLERY_REFERENCES / name).exists():
        return GALLERY_REFERENCES / name, False
    if (rendered / name).exists():
        return rendered / name, True
    return None, False


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--rendered", type=Path, required=True, help="ContactSheetRenderTests' folder")
    parser.add_argument("--out", type=Path, required=True, help="where the sheets go")
    parser.add_argument("--width", type=int, default=260, help="a frame's width in pixels")
    parser.add_argument("--quality", type=int, default=72, help="JPEG quality")
    args = parser.parse_args()

    manifest = json.loads((args.rendered / "manifest.json").read_text())
    branching = branching_entries()
    args.out.mkdir(parents=True, exist_ok=True)
    work = args.out / "frames"
    work.mkdir(exist_ok=True)

    sections: dict[str, list[dict]] = {}
    for entry in sorted(manifest, key=lambda e: int(e["sectionOrder"])):
        sections.setdefault(entry["section"], []).append(entry)

    for index, (section, entries) in enumerate(sections.items(), start=1):
        frames, accessibility = [], []
        for entry in entries:
            for suffix, column in COLUMNS:
                picture, rendered = picture_for(entry, suffix, args.rendered)
                if picture is None:
                    continue
                label = f"{entry['name']} · {entry['variantName']} · {column}" + (f"\n{RENDERED_NOTE}" if rendered else "")
                frames.append(frame(picture, label, work / f"{entry['id']}--{suffix}.png", args.width))
            if entry["id"] in branching:
                picture, _ = picture_for(entry, ACCESSIBILITY[0], args.rendered)
                if picture is not None:
                    label = f"{entry['name']} · {entry['variantName']} · {ACCESSIBILITY[1]}\n{RENDERED_NOTE}"
                    accessibility.append(frame(picture, label, work / f"{entry['id']}--ax.png", args.width))
        sheet(frames, f"{section}: light and dark, iPhone and iPad", len(COLUMNS),
              args.out / f"{index:02}-{slug(section)}.jpg", args.quality)
        if accessibility:
            sheet(accessibility, f"{section}: the largest text size, where the layout changes", 4,
                  args.out / f"{index:02}-{slug(section)}-ax5.jpg", args.quality)

    app = sorted(APP_REFERENCES.glob("*.png"))
    app = [p for p in app if not p.name.endswith(".failed.png")]
    frames = [frame(p, p.stem, work / f"app--{p.name}", args.width) for p in app]
    sheet(frames, "The app's screens (committed references)", 6, args.out / f"{len(sections) + 1:02}-app.jpg", args.quality)

    shutil.rmtree(work)
    total = sum(p.stat().st_size for p in args.out.glob("*.jpg"))
    print(f"{len(list(args.out.glob('*.jpg')))} sheets, {total / 1_000_000:.1f} MB in {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
