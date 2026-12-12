---
name: mockups
description: Keep Thingforge's design mockups as plain HTML in forge-ios `docs/mockups/`. Use when Alex hands over a design export (Claude Design HTML, PDFs), when reviewing or editing mockups, when writing the brief for the next design round, or when sending mockups to Figma or Penpot.
---
The rules are the *Mockups* line in `CLAUDE.md`; the layout and conventions are in `docs/mockups/README.md`; the plan is `docs/plans/mockups-in-repo.md` (forge-ios#129). The steps:

1. **An export arrives** (a Claude Design `.html`, several MB): never commit it as it is. Import it into a new round folder, `docs/mockups/<effort>/round-<n>/`, with `python3 tools/mockups/import_bundle.py <export.html> <round folder>`. The export is a two-level self-unpacking bundle; the importer keeps each frame's static markup, drops React, the runtime and the fonts, restores the renamed SVG attributes (`sc-camel-view-box` → `viewBox`), and stores images once by content hash. Until the importer exists (forge-ios#129), stop and say so rather than committing the export.
2. **Received rounds are read-only.** Fix nothing in them; edits go in `<effort>/working/`, or become the next round.
3. **Working frames use the tokens:** colours, radii and spacing from `docs/mockups/_shared/tokens.css` (generated in forge from `design/tokens`). A value with no token: add it to forge's tokens first, or leave a comment saying why it's a one-off.
4. **One state of one screen per file**, at the device's size: iPhone 440 × 956 (smaller phone 402 × 874, on its side 956 × 440), iPad 1024 × 1366. Name it from the frame's title: `2.7-ipad-dark-ember.html`. No scripts, no external URLs, system fonts only, SF Symbols drawn as SVG.
5. **Render before committing:** `python3 tools/mockups/render.py <folder>` writes a JPEG contact sheet per flow into `renders/` (committed); full-size PNGs stay local. Show the contact sheets in the PR description: GitHub doesn't render HTML.
6. **Review every round** in `docs/reports/<date>-mockups-round-<n>.md`: what came back (contact sheets), what works, what to change (numbered), and the asks for the next round. Put the asks into the effort's brief (`docs/plans/<effort>-mockups.md`) and rebuild the kit Alex hands to the design tool.
7. **Into Figma** (when Alex asks): the Figma connector's `html_to_figma` takes one self-contained frame (inline `_shared/` CSS and images as data URIs), up to 20 frames per call with a CSS selector. Check his seat allows editing with one frame first. **Into Penpot:** renders as images, or SVG; tokens through Penpot's DTCG import.
8. **Docs pass:** the effort's README links, the plan's steps, the month's log, and the `docs/mockups/index.html` list.

Viewing: open `docs/mockups/index.html` in Safari or in Claude's built-in browser; every page opens from disk.
