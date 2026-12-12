#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Import a folder (or .zip) of plain HTML mockups, as Claude Design hands them over when asked
for files, into a round.

    python3 tools/mockups/import_folder.py <folder or .zip> --round <folder> [--title …] [--replace-image HASH]

The folder holds `frames/*.html` (one page per frame), `assets/` (images), and `flows/*.html`,
one page per flow laying its frames out as `<figure>`s with a caption, an `<iframe>` sized to
the device, and a note. This copies each frame into `<round>/<NN-flow>/<title>.html`, stores
images once by content hash, removes web-font links, refuses scripts and other external URLs,
and keeps every frame's note in `source.json` and on the round's `index.html`.
Use `import_bundle.py` for Claude Design's self-unpacking `.html` exports instead.
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import html
import json
import re
import sys
import tempfile
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from import_bundle import IMAGE_TYPES, PLACEHOLDER, FormatError, slug, write_index  # noqa: E402

FONT_LINK = re.compile(r'<link[^>]+href="https://fonts\.(googleapis|gstatic)\.com[^"]*"[^>]*>\s*')
EXTERNAL = re.compile(r'(?:src|href)="(?:https?:)?//|url\(\s*["\']?(?:https?:)?//')


def find_root(path: Path, scratch: Path) -> Path:
    if path.suffix == ".zip":
        with zipfile.ZipFile(path) as archive:
            archive.extractall(scratch)
        path = scratch
    hits = [p.parent for p in path.rglob("flows") if p.is_dir() and (p.parent / "frames").is_dir()]
    if len(hits) != 1:
        raise FormatError("expected one folder holding flows/ and frames/")
    return hits[0]


def text(fragment: str) -> str:
    fragment = re.sub(r"<br\s*/?>", "\n", fragment)
    return html.unescape(re.sub(r"<[^>]+>", "", fragment)).strip()


def figures(flow_page: str) -> list[dict]:
    found = []
    for figure in re.findall(r"<figure\b.*?</figure>", flow_page, re.S):
        caption = re.search(r"<figcaption[^>]*>(.*?)</figcaption>", figure, re.S)
        frame = re.search(r'<iframe[^>]+src="\.\./frames/([^"]+)"[^>]*style="[^"]*width:\s*(\d+)px;\s*height:\s*(\d+)px', figure)
        if not caption or not frame:
            raise FormatError("a figure without a caption or a sized iframe")
        note = re.search(r"</iframe>\s*<div[^>]*>(.*?)</div>\s*</figure>", figure, re.S)
        found.append({"title": text(caption.group(1)), "source": frame.group(1),
                      "width": int(frame.group(2)), "height": int(frame.group(3)),
                      "note": text(note.group(1)) if note else ""})
    if not found:
        raise FormatError("a flow page without figures")
    return found


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("source", type=Path)
    parser.add_argument("--round", required=True, type=Path)
    parser.add_argument("--title")
    parser.add_argument("--replace-image", action="append", default=[], metavar="HASH",
                        help="an image (the 16-character hash its asset would be named by) to replace with a placeholder")
    args = parser.parse_args()
    today = dt.date.today().isoformat()
    replaced, seen = set(args.replace_image), set()
    try:
        with tempfile.TemporaryDirectory() as scratch:
            root = find_root(args.source, Path(scratch))
            assets = args.round / "assets"
            assets.mkdir(parents=True, exist_ok=True)

            def store(match: re.Match) -> str:
                image = root / "assets" / match.group(2)
                if not image.is_file():
                    raise FormatError(f"missing asset {match.group(2)}")
                data = image.read_bytes()
                digest = hashlib.sha256(data).hexdigest()[:16]
                seen.add(digest)
                ext = image.suffix.lower().lstrip(".")
                if ext not in IMAGE_TYPES.values():
                    raise FormatError(f"unknown image type {image.name}")
                if digest in replaced:
                    data, digest, ext = PLACEHOLDER.encode(), "placeholder", "svg"
                target = assets / f"{digest}.{ext}"
                if not target.exists():
                    target.write_bytes(data)
                return f"{match.group(1)}../assets/{digest}.{ext}{match.group(3)}"

            flows = []
            pages = sorted(root.glob("flows/*.html"), key=lambda p: int(re.sub(r"\D", "", p.stem) or 0))
            for page in pages:
                content = page.read_text(encoding="utf-8")
                title = text(re.search(r"<title>(.*?)</title>", content, re.S).group(1))
                number = re.match(r"\s*(\d+)", title)
                name = re.sub(r"^\s*\d+\s*·\s*", "", title)
                flow_dir_name = (f"{int(number.group(1)):02d}-" if number else "") + slug(name, 40)
                (args.round / flow_dir_name).mkdir(parents=True, exist_ok=True)
                frames, used = [], set()
                for figure in figures(content):
                    markup = (root / "frames" / figure["source"]).read_text(encoding="utf-8")
                    markup = FONT_LINK.sub("", markup)
                    markup = re.sub(r'((?:src|href)=")\.\./assets/([^"]+)(")', store, markup)
                    markup = re.sub(r'(url\(["\']?)\.\./assets/([^"\')]+)(["\']?\))', store, markup)
                    if re.search(r"<script\b", markup):
                        raise FormatError(f"script in {figure['source']}")
                    if EXTERNAL.search(markup):
                        raise FormatError(f"external URL in {figure['source']}")
                    markup = markup.replace("<head>", f"<head>\n<!-- Received from Claude Design ({figure['source']}), "
                                            f"imported by tools/mockups/import_folder.py on {today}. Never edit a received round. -->", 1)
                    file_name = slug(figure["title"])
                    while file_name in used:
                        file_name += "-2"
                    used.add(file_name)
                    (args.round / flow_dir_name / f"{file_name}.html").write_text(markup, encoding="utf-8")
                    frames.append({"title": figure["title"], "file": f"{flow_dir_name}/{file_name}.html",
                                   "width": figure["width"], "height": figure["height"], "note": figure["note"],
                                   "received": figure["source"]})
                flows.append({"flow": flow_dir_name, "title": title, "frames": frames})
                print(f"{flow_dir_name}: {len(frames)} frames")
    except FormatError as error:
        print(f"import_folder: {error}. Check the folder before committing anything.", file=sys.stderr)
        return 1
    unknown = replaced - seen
    if unknown:
        print(f"import_folder: no image with hash {', '.join(sorted(unknown))}", file=sys.stderr)
        return 1
    record = {"imported": today, "source": args.source.name,
              "sha256": hashlib.sha256(args.source.read_bytes()).hexdigest() if args.source.is_file() else None,
              "flows": flows, "replacedImages": sorted(replaced)}
    (args.round / "source.json").write_text(json.dumps(record, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    write_index(args.round, args.title or args.round.name, flows)
    return 0


if __name__ == "__main__":
    sys.exit(main())
