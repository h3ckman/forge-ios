# Plan: design mockups as HTML in the repo ([h3ckman/forge-ios#129](https://github.com/h3ckman/forge-ios/issues/129))

**Status:** done (2026-12-16) · **Updated:** 2026-12-16

**Outcome:** Built and used: the importer and renderer ([#120](https://github.com/h3ckman/forge-ios/pull/120)) brought in three rounds of the navigation rework. forge's `12-cleanup` retires the tools and the `mockups` skill.

**Goal:** every round of mockups lives in forge-ios as plain HTML pages: one file per screen state, styled from forge's design tokens. Anyone can open them in a browser; Claude edits them like code; GitHub shows PNG renders in pull requests; a finished round goes into Figma or Penpot when a canvas is wanted. No design tool is the source of truth, and nothing has to be synced.

First user: the navigation rework ([`navigation-rework.md`](navigation-rework.md), [`navigation-rework-mockups.md`](navigation-rework-mockups.md)), round 1 now and round 2 when it arrives.

## What Claude Design exports (checked on round 1, 2026-12-12)
The three exports (Library, Discover, Create: 4.7–8.4 MB each) are **self-unpacking pages**, not plain HTML:
- **Two layers of bundles.** The outer page holds a manifest of gzip-compressed, base64 resources and a canvas template: one `<section class="board">` per frame, with the frame's title ("2.1 Library · light · ember") and an `<iframe>` sized to the device (440 × 956 or 1024 × 1366). Each frame is itself another bundle.
- **Inside each frame:** React and ReactDOM, a generated "dc-runtime" script, seven Inter font files (from Google Fonts, SIL OFL 1.1), a few JPEG photos, and the frame's markup inside `<x-dc>`. Its "logic" component is empty, so the markup is the design.
- **The markup is good static HTML:** absolutely positioned `div`s with inline styles, inline SVG for icons and part renders, `backdrop-filter` for glass, system fonts first (`-apple-system, 'SF Pro Text', …, Inter`). About 22 KB per frame once the fonts are dropped.
- **Two quirks:** SVG attributes are renamed for the runtime (`sc-camel-view-box` for `viewBox`, `sc-camel-preserve-aspect-ratio` for `preserveAspectRatio`), and the runtime renames them back; colours are **hard-coded hex values** (`#C2410C`, `#F2F2F7`…), not tokens.

So the export carries about 200 KB of runtime and fonts per frame around 22 KB of design. Unwrapped, a round of 35 frames is roughly 1 MB of HTML plus shared images.

## The pattern
Two kinds of mockup, kept apart:
1. **Received rounds** are what a design tool sent, unwrapped into plain HTML and **never edited**: the record of what was proposed. Like plans in `done/`, they're kept.
2. **The working set** is what we edit, by hand or with Claude: tokenized (colours and spacing from `tokens.css`), using shared device frames and a few shared parts (tab bar, glass, list rows). It starts as a copy of the latest received round and becomes what the app is built from.

A round's review lives in `docs/reports/` (like [`2026-12-12-mockups-round-1.md`](../../reports/2026-12-12-mockups-round-1.md)); the brief for the next round says what to change. Each frame is **one state of one screen on one device**, named so a sorted folder reads as a story.

## Folder structure
```
docs/mockups/
  README.md                    how this works; how to view, import, edit, render, export
  index.html                   every effort and round, as links
  _shared/
    tokens.css                 generated from forge design/tokens (light, dark, increased contrast)
    frame.css                  device frames, glass, the tab bar, list rows, type roles
    gallery.css                the boards pages (frames side by side, titles)
    art/                       shared SVG part renders and the camera photo slot
  navigation-rework/           one folder per effort, named like its plan
    README.md                  links: plan, brief, reviews, issue
    round-1/                   received, never edited
      index.html               the boards page: every frame with its title
      02-library/
        2.1-library-light-ember.html
        2.1-library-dark-ember.html
        …
      05-create/  10-discover/
      assets/                  images, named by content hash (shared across frames, no duplicates)
      renders/                 a JPEG contact sheet per flow (committed); per-frame PNGs are local only
    round-2/                   received, never edited
    working/                   the set we edit; same layout as a round
```
- **File names:** `<flow number>.<state>-<slug>-<device or theme>.html`, from the frame's own title (`2.7 iPad · dark · ember` → `2.7-ipad-dark-ember.html`).
- **Each frame file** is a complete page with no scripts: `<link>`s to `_shared/` and `../assets/`, then the frame. It opens straight from disk (`file://`), so no server is needed.
- **The boards page** (`index.html`) lays the frames out in a grid with their titles, as the export's canvas did, using plain `<iframe>`s to the frame files.

## Tools (`tools/mockups/`, Python 3, standard library only)
| Command | Does |
|---|---|
| `import_bundle.py <export.html> <round folder>` | Unpacks both layers. Keeps each frame's `<x-dc>` markup and its `<style>`s; drops React, the runtime and the fonts; renames `sc-camel-*` attributes back; writes images to `assets/` by content hash; names files from the board titles; writes the round's `index.html`. Fails loudly if the format changes (an unknown resource type, a frame without `<x-dc>`) |
| `tokenize.py <round folder> --to working/` | Copies a round into the working set and replaces hex colours that match a token, per the frame's appearance (light or dark from its title), with `var(--color-…)`; lists the colours that match nothing, for a person to decide |
| `render.py <folder>` | Renders every frame to PNG at 2× (local only, gitignored) and a JPEG contact sheet per flow into `renders/` (committed, about 150 KB each). Uses WebKit through a small Swift script (`WKWebView.takeSnapshot`), so it matches Safari and needs nothing installed |
| `check.py` | Run by the docs check: no scripts or external URLs in frame files, every flow's contact sheet is newer than its frames, the boards page lists every frame |

**`tokens.css`** comes from forge: forge's tokens README already says CSS and Kotlin generators will read the same files. Plan: `tools/tokens/css.py` in **forge** writes `design/tokens/css/tokens.css` (custom properties; light by default; `prefers-color-scheme: dark` and a `[data-appearance]` attribute for frames that are always one appearance). forge-ios copies it into `docs/mockups/_shared/` with the forge commit in its header, the way `Tokens.generated.swift` is handled. The forge web app will use the same file later.

## Viewing, reviewing, exporting
- **Locally:** open `docs/mockups/index.html` in Safari, or in Claude's built-in browser.
- **In pull requests:** GitHub doesn't render HTML, so every PR that changes frames commits the flows' contact sheets and shows them in its description.
- **Sharing a round:** publish its boards page as a private Claude artifact when someone without the repo needs to look; optional.
- **Into Figma:** the Figma connector's `html_to_figma` takes one frame file (made self-contained by inlining `_shared/` and the images) and makes editable layers, up to 20 frames per call. It needs an editor seat; Alex's Starter plan has a view seat, so check with one frame first.
- **Into Penpot:** frame renders as images, or SVG; Penpot's own token import reads DTCG directly.

## Rules for Claude (a skill, and a line in CLAUDE.md)
The rules for Claude are a *Mockups* line in `CLAUDE.md`; the steps are a project skill, `.claude/skills/mockups/SKILL.md`; `docs/mockups/README.md` is for people (layout, conventions, viewing) and holds no Claude rules. All three are in (2026-12-12). What they say:
1. **Import every export with `import_bundle.py`**; never commit a Claude Design export as it came (8 MB of runtime and fonts).
2. **Received rounds are read-only.** Edits go in `working/`, or become the next round.
3. **Use the tokens.** In `working/`, colours, radii and spacing come from `tokens.css` variables; a value that has no token is either added to forge's tokens first, or marked with a comment saying why.
4. **System look, SF Symbols as SVG, no new fonts.** Frames use the system font stack; Inter stays out (it was only the export's fallback).
5. **One state per file**, at the device's size: iPhone 440 × 956 (and 402 × 874 for a smaller phone), iPad 1024 × 1366; a phone on its side 956 × 440.
6. **Render before committing** (`render.py`), and put the contact sheets in the PR. Full-size PNGs stay local.
7. **Review each round in `docs/reports/`** and write the next round's asks into the brief.
8. **No real people, logos or network details**, as the brief already says.

Whether a skill is worth it: yes, because the import, tokenize, render and review steps repeat every round, and the skill keeps them in order. The rules are short enough that the skill is mostly a checklist pointing at the README.

## Steps, in order
| # | Step | Repo | Issue | State |
|---|---|---|---|---|
| 1 | `tools/tokens/css.py` and `design/tokens/css/tokens.css` | forge | to open | not started |
| 2 | `tools/mockups/import_bundle.py`; import round 1 of the navigation rework | forge-ios | #129 | done: 35 frames, under 1 MB (from 18 MB of exports); one stock photo replaced by a placeholder |
| 3 | `render.py` and renders for round 1; `docs/mockups/index.html` and the boards pages | forge-ios | #129 | done (WebKit through `snapshot.swift`, outside Claude's sandbox) |
| 4 | `tokenize.py`; `working/` from round 1 | forge-ios | #129 | not started |
| 5 | README, the skill and the CLAUDE.md line | forge-ios | #129 | done |
| 5b | `check.py` in the docs check | forge-ios | #129 | not started |
| 6 | Round 2 imported: it came as a plain folder, so `import_folder.py` joined `import_bundle.py` | forge-ios | #119 | done (67 frames with notes) |

## How we'll know it's done
- Round 1 opens from `docs/mockups/index.html` with no network and no scripts, and matches the exported PDFs frame for frame.
- A round of 35 frames costs under about 2 MB in git, contact sheets included.
- Changing a colour token in forge and re-copying `tokens.css` changes every working frame that uses it.
- One frame goes into Figma through `html_to_figma` and keeps its text editable.

## Learned while building (2026-12-12)
- **Check every image's licence before committing.** Round 1's camera photo was a watermarked Unsplash+ preview, visible only in the HTML export (the PDF showed a placeholder). The importer's `--replace-image` swaps such an image for a plain placeholder and records it in `source.json`.
- **WebKit can't start inside Claude's sandbox**, so `render.py` runs from a terminal tab. Claude's built-in browser shows local files as static snapshots without their images or iframes, so it's no substitute for rendering.

## Open questions for Alex
1. **forge-ios or forge?** The plan puts mockups in forge-ios (they're iPhone and iPad screens) and the CSS generator in forge (the web app will need it). Alternatively, everything in forge `design/mockups/`, shared with Android later.
2. **Keep received rounds**, or only the working set plus PNG renders of each round? Keeping them costs about 1 MB a round.
3. **The working set**: edit it by hand and with Claude between design rounds, or always go back to the design tool and only import?

<!-- When it's finished: set **Status:** done (<date>), add the line below, move anything lasting into a decision or a kept-current doc, and move this file to docs/plans/done/ (git mv). Never delete a plan. -->
<!-- **Outcome:** <what landed, what didn't, where it lives now> -->
