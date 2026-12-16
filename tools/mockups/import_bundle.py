#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Import a Claude Design HTML export into a round of plain HTML mockups.

    python3 tools/mockups/import_bundle.py <export.html> [<export.html> ...] --round <folder>

A Claude Design export is a self-unpacking page: a manifest of base64, gzip-compressed
resources and a canvas template with one titled board per frame. Each frame is itself such
a page, holding React, a generated runtime, web fonts, images and the frame's markup inside
`<x-dc>`. This keeps only the markup: one plain HTML file per frame, images stored once by
content hash in the round's `assets/`, no scripts and no fonts, and an `index.html` laying the
frames out as the export's canvas did. Received rounds are never edited afterwards
(docs/mockups/README.md, docs/plans/done/mockups-in-repo.md).

Standard library only. Fails loudly when the export doesn't look as expected.
"""
from __future__ import annotations

import argparse
import base64
import datetime as dt
import gzip
import hashlib
import html
import json
import re
import sys
import unicodedata
from pathlib import Path

IMAGE_TYPES = {"image/jpeg": "jpg", "image/png": "png", "image/svg+xml": "svg", "image/webp": "webp", "image/gif": "gif"}
DROPPED_TYPES = ("font/", "application/font", "application/x-font", "text/javascript", "application/javascript")

# Stands in for an image that can't be committed (a stock photo without a licence for a public
# repo, say): a plain gradient, so the frame's layout and glass still read.
PLACEHOLDER = """<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="1600" viewBox="0 0 1200 1600">
<defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8a8580"/><stop offset="0.55" stop-color="#5c5752"/><stop offset="1" stop-color="#2f2c29"/></linearGradient></defs>
<rect width="1200" height="1600" fill="url(#g)"/>
</svg>
"""


class FormatError(Exception):
    pass


def bundle_block(page: str, name: str):
    match = re.search(r'<script type="__bundler/%s">\s*(.*?)\s*</script>' % re.escape(name), page, re.S)
    if not match:
        raise FormatError(f"no __bundler/{name} block")
    return json.loads(match.group(1))


def resources(page: str) -> dict[str, tuple[str, bytes]]:
    found = {}
    for key, entry in bundle_block(page, "manifest").items():
        data = base64.b64decode(entry["data"])
        if entry.get("compressed"):
            data = gzip.decompress(data)
        found[key] = (entry["mime"], data)
    return found


def slug(text: str, limit: int = 48) -> str:
    text = unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode()
    text = re.sub(r"[^A-Za-z0-9.]+", "-", text).strip("-").lower()
    return text[:limit].rstrip("-.")


def camel(name: str) -> str:
    head, *rest = name.split("-")
    return head + "".join(part.capitalize() for part in rest)


def frame_markup(frame_page: str, title: str) -> tuple[str, str, dict[str, tuple[str, bytes]]]:
    """The frame's own styles and markup, and the resources it references."""
    found = resources(frame_page)
    template = bundle_block(frame_page, "template")
    start, end = template.find("<x-dc>"), template.find("</x-dc>")
    helmet_end = template.find("</helmet>", start)
    if min(start, end, helmet_end) < 0:
        raise FormatError(f"frame '{title}': no <x-dc> or <helmet>")
    helmet = template[start:helmet_end]
    styles = "\n".join(re.findall(r"<style>(.*?)</style>", helmet, re.S))
    styles = re.sub(r"(/\*[^*]*\*/\s*)?@font-face\s*\{[^}]*\}\s*", "", styles).strip()
    body = template[helmet_end + len("</helmet>"):end].strip()
    body = re.sub(r"\bsc-camel-([a-z-]+)=", lambda m: camel(m.group(1)) + "=", body)
    if "sc-camel-" in body:
        raise FormatError(f"frame '{title}': unhandled sc-camel attribute")
    return styles, body, found


def store_images(markup: str, found: dict[str, tuple[str, bytes]], assets: Path, title: str,
                 replaced: set[str], seen: set[str]) -> str:
    def replace(match: re.Match) -> str:
        key = match.group(2)
        if key not in found:
            return match.group(0)
        mime, data = found[key]
        if mime not in IMAGE_TYPES:
            raise FormatError(f"frame '{title}': {mime} referenced from markup")
        digest = hashlib.sha256(data).hexdigest()[:16]
        seen.add(digest)
        if digest in replaced:
            mime, data, digest = "image/svg+xml", PLACEHOLDER.encode(), "placeholder"
        name = digest + "." + IMAGE_TYPES[mime]
        target = assets / name
        if not target.exists():
            target.write_bytes(data)
        return f"{match.group(1)}../assets/{name}{match.group(3)}"

    markup = re.sub(r'((?:src|href)=")([0-9a-f-]{36})(")', replace, markup)
    markup = re.sub(r'(url\(["\']?)([0-9a-f-]{36})(["\']?\))', replace, markup)
    for mime, _ in found.values():
        if not (mime in IMAGE_TYPES or mime.startswith(DROPPED_TYPES)):
            raise FormatError(f"frame '{title}': unknown resource type {mime}")
    if re.search(r"<script\b", markup):
        raise FormatError(f"frame '{title}': script inside the frame")
    return markup


def boards(outer: str) -> list[tuple[str, str, int, int]]:
    template = bundle_block(outer, "template")
    found = re.findall(
        r'<section class="board"><h2>(.*?)</h2><iframe src="about:blank#([0-9a-f-]{36})"[^>]*width="(\d+)" height="(\d+)"',
        template)
    if not found:
        raise FormatError("no boards in the canvas template")
    return [(html.unescape(t), key, int(w), int(h)) for t, key, w, h in found]


FRAME = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width={width}">
<title>{title}</title>
<!-- Received from Claude Design ("{source}"), imported by tools/mockups/import_bundle.py on {date}. Never edit a received round. -->
<style>
{styles}
html, body {{ margin: 0; background: #1c1c1e; }}
</style>
</head>
<body>
{body}
</body>
</html>
"""

INDEX = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>{title}</title>
<!-- Generated by tools/mockups/import_bundle.py. -->
<style>
html {{ background: #f5f4ef; color: #1f1e1d; font: 14px/1.4 -apple-system, system-ui, sans-serif; }}
body {{ margin: 0; padding: 40px; }}
h1 {{ font-size: 22px; margin: 0 0 4px; }}
h2 {{ font-size: 17px; margin: 40px 0 16px; }}
p {{ margin: 0; color: #6b6a68; }}
.boards {{ display: flex; flex-wrap: wrap; gap: 32px; align-items: flex-start; }}
.board h3 {{ margin: 0 0 8px; font-size: 13px; font-weight: 500; color: #6b6a68; }}
.board a {{ color: inherit; }}
.board iframe {{ display: block; border: 0; background: #fff; box-shadow: 0 1px 3px rgba(0,0,0,.12); }}
.board .note {{ margin-top: 10px; padding: 10px 12px; border-radius: 10px; background: #fff6c7; color: #333; font-size: 13px; white-space: pre-line; }}
</style>
</head>
<body>
<h1>{title}</h1>
<p>Received round: plain HTML imported from the design tool's export. Open a frame on its own from its title.</p>
{flows}
</body>
</html>
"""


def import_export(path: Path, round_dir: Path, today: str, replaced: set[str], seen: set[str]) -> dict:
    outer = path.read_text(encoding="utf-8")
    source = html.unescape(re.search(r"<title>(.*?)</title>", outer, re.S).group(1)).strip()
    number = re.search(r"(\d+)", source)
    flow_name = re.sub(r"^Design\s*-\s*\d+\s*·\s*", "", source)
    flow_dir_name = (f"{int(number.group(1)):02d}-" if number else "") + slug(flow_name, 40)
    flow_dir = round_dir / flow_dir_name
    assets = round_dir / "assets"
    flow_dir.mkdir(parents=True, exist_ok=True)
    assets.mkdir(exist_ok=True)
    pages = resources(outer)
    frames, used = [], set()
    for title, key, width, height in boards(outer):
        mime, data = pages[key]
        if mime != "text/html":
            raise FormatError(f"board '{title}' is {mime}, not a page")
        styles, body, found = frame_markup(data.decode("utf-8"), title)
        body = store_images(body, found, assets, title, replaced, seen)
        name = slug(title)
        while name in used:
            name += "-2"
        used.add(name)
        (flow_dir / f"{name}.html").write_text(FRAME.format(
            width=width, title=html.escape(title), source=html.escape(source), date=today,
            styles=styles, body=body), encoding="utf-8")
        frames.append({"title": title, "file": f"{flow_dir_name}/{name}.html", "width": width, "height": height})
    return {"export": path.name, "title": source, "flow": flow_dir_name,
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(), "frames": frames}


def write_index(round_dir: Path, title: str, flows: list[dict]) -> None:
    parts = []
    for flow in flows:
        cells = "\n".join(
            f'<section class="board"><h3><a href="{html.escape(f["file"])}">{html.escape(f["title"])}</a></h3>'
            f'<iframe src="{html.escape(f["file"])}" title="{html.escape(f["title"])}" width="{f["width"]}" '
            f'height="{f["height"]}" loading="lazy"></iframe>'
            + (f'<div class="note" style="width:{f["width"]}px">{html.escape(f["note"])}</div>' if f.get("note") else "")
            + "</section>"
            for f in flow["frames"])
        parts.append(f'<h2>{html.escape(flow["title"])}</h2>\n<div class="boards">\n{cells}\n</div>')
    (round_dir / "index.html").write_text(INDEX.format(title=html.escape(title), flows="\n".join(parts)), encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("exports", nargs="+", type=Path, help="Claude Design .html exports")
    parser.add_argument("--round", required=True, type=Path, help="the round folder to write, e.g. docs/mockups/<effort>/round-1")
    parser.add_argument("--title", help="the round's title on its index page")
    parser.add_argument("--replace-image", action="append", default=[], metavar="HASH",
                        help="an image (the 16-character hash its asset would be named by) to replace with a "
                             "placeholder, for images that can't be committed; repeatable")
    args = parser.parse_args()
    today = dt.date.today().isoformat()
    args.round.mkdir(parents=True, exist_ok=True)
    record_path = args.round / "source.json"
    record = json.loads(record_path.read_text()) if record_path.exists() else {"imported": today, "flows": []}
    flows = {f["flow"]: f for f in record["flows"]}
    replaced = set(args.replace_image) | set(record.get("replacedImages", []))
    seen: set[str] = set()
    try:
        for path in args.exports:
            flow = import_export(path, args.round, today, replaced, seen)
            flows[flow["flow"]] = flow
            print(f"{flow['flow']}: {len(flow['frames'])} frames")
    except FormatError as error:
        print(f"import_bundle: {error}. The export format may have changed; check before committing anything.", file=sys.stderr)
        return 1
    unknown = set(args.replace_image) - seen
    if unknown:
        print(f"import_bundle: no image with hash {', '.join(sorted(unknown))}", file=sys.stderr)
        return 1
    record["flows"] = sorted(flows.values(), key=lambda f: f["flow"])
    record["replacedImages"] = sorted(replaced)
    record_path.write_text(json.dumps(record, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    write_index(args.round, args.title or args.round.name.replace("-", " ").capitalize(), record["flows"])
    return 0


if __name__ == "__main__":
    sys.exit(main())
