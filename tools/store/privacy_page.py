#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
"""Builds the privacy page for thingforge.app/privacy from docs/store/privacy-policy.md.

The Markdown is the source; the HTML is generated so the two never drift. It handles the
small subset the policy uses: headings, paragraphs, bullet lists, one table, bold and links.
The italic status line at the top is the repo's, not the page's, and is left out.

    python3 tools/store/privacy_page.py          # writes docs/store/privacy/index.html
    python3 tools/store/privacy_page.py --check  # fails if the page is out of date
"""
import html
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
SOURCE = ROOT / "docs/store/privacy-policy.md"
PAGE = ROOT / "docs/store/privacy/index.html"

STYLE = """
:root { color-scheme: light dark; --accent: #C2410C; }
@media (prefers-color-scheme: dark) { :root { --accent: #FF6A2E; } }
body { font: 17px/1.55 -apple-system, BlinkMacSystemFont, "Helvetica Neue", sans-serif;
       max-width: 44rem; margin: 0 auto; padding: 2.5rem 1.25rem 4rem; }
h1 { font-size: 2rem; line-height: 1.2; margin-bottom: .25rem; }
h2 { font-size: 1.25rem; margin-top: 2.25rem; }
a { color: var(--accent); }
table { border-collapse: collapse; width: 100%; font-size: .92rem; display: block; overflow-x: auto; }
th, td { text-align: left; vertical-align: top; padding: .5rem .6rem; border-bottom: 1px solid color-mix(in srgb, currentColor 18%, transparent); }
th { font-weight: 600; }
.meta { color: color-mix(in srgb, currentColor 60%, transparent); margin-top: 0; }
"""


def inline(text: str) -> str:
    text = html.escape(text, quote=False)
    text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)
    text = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", r'<a href="\2">\1</a>', text)
    return text


def render(markdown: str) -> str:
    lines = markdown.splitlines()
    out: list[str] = []
    title = "Privacy"
    i = 0
    while i < len(lines):
        line = lines[i]
        if not line.strip() or (line.startswith("_Status:") and line.endswith("_")):
            i += 1
        elif line.startswith("# "):
            title = line[2:].strip()
            out.append(f"<h1>{inline(title)}</h1>")
            i += 1
        elif line.startswith("## "):
            out.append(f"<h2>{inline(line[3:].strip())}</h2>")
            i += 1
        elif line.startswith("- "):
            items = []
            while i < len(lines) and lines[i].startswith("- "):
                items.append(f"<li>{inline(lines[i][2:].strip())}</li>")
                i += 1
            out.append("<ul>" + "".join(items) + "</ul>")
        elif line.startswith("|"):
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                rows.append([c.strip() for c in lines[i].strip().strip("|").split("|")])
                i += 1
            head, body = rows[0], [r for r in rows[1:] if not set("".join(r)) <= set("-: ")]
            table = "<table><thead><tr>" + "".join(f"<th>{inline(c)}</th>" for c in head) + "</tr></thead><tbody>"
            table += "".join("<tr>" + "".join(f"<td>{inline(c)}</td>" for c in r) + "</tr>" for r in body)
            out.append(table + "</tbody></table>")
        else:
            paragraph = []
            while i < len(lines) and lines[i].strip() and not lines[i].startswith(("#", "- ", "|")):
                paragraph.append(lines[i].strip())
                i += 1
            text = inline(" ".join(paragraph))
            css = ' class="meta"' if paragraph[0].startswith("**Effective:**") else ""
            out.append(f"<p{css}>{text}</p>")
    body = "\n".join(out)
    return f"""<!DOCTYPE html>
<!-- Generated from docs/store/privacy-policy.md by tools/store/privacy_page.py: edit the Markdown. -->
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{html.escape(title)}</title>
<link rel="canonical" href="https://thingforge.app/privacy">
<style>{STYLE}</style>
</head>
<body>
{body}
</body>
</html>
"""


def main() -> int:
    page = render(SOURCE.read_text(encoding="utf-8"))
    if "--check" in sys.argv:
        if not PAGE.exists() or PAGE.read_text(encoding="utf-8") != page:
            print(f"{PAGE.relative_to(ROOT)} is out of date: run tools/store/privacy_page.py", file=sys.stderr)
            return 1
        return 0
    PAGE.parent.mkdir(parents=True, exist_ok=True)
    PAGE.write_text(page, encoding="utf-8")
    print(f"wrote {PAGE.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
