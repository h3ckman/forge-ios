# Mockups

_Status: importer and renderer built, round 1 of the navigation rework imported ([forge-ios#129](https://github.com/h3ckman/forge-ios/issues/129)), 2026-12-12; tokens.css and the working set still to come. Plan: [`plans/mockups-in-repo.md`](../plans/mockups-in-repo.md)._

Thingforge's design mockups live here as plain HTML: one file per state of a screen, styled from forge's design tokens, opened straight from disk in a browser, and edited like code. No design tool is the source of truth. A round can still go to Figma or Penpot when a canvas is wanted.

## Layout
```
docs/mockups/
  README.md          this page
  index.html         every effort and round, as links
  _shared/           tokens.css (from forge), frame.css, gallery.css, art/
  <effort>/          one folder per piece of work, named like its plan
    README.md        links: plan, brief, reviews, issue
    round-1/         received from a design tool, never edited
      index.html     the boards page: every frame with its title
      <flow>/<frame>.html
      assets/        images, named by content hash
      renders/       a JPEG contact sheet per flow
    round-2/ …
    working/         the set we edit; laid out like a round
```

## Conventions
- **Received rounds are kept as they came** (unwrapped from the design tool's export into plain HTML) and never edited; changes go in `working/` or come back as the next round.
- **Working frames take their colours, radii and spacing from `_shared/tokens.css`**, so a token change in forge reaches every frame.
- **One state of one screen per file, at the device's size:** iPhone 440 × 956, a smaller iPhone 402 × 874, a phone on its side 956 × 440, iPad 1024 × 1366. Files are named from the frame's title, such as `2.7-ipad-dark-ember.html`.
- **Plain pages:** no scripts, no external URLs, the system font, SF Symbols drawn as inline SVG.
- **Each flow has a contact sheet** in `renders/`, which is what pull requests show (GitHub doesn't display HTML).
- **Each round is reviewed** in `docs/reports/<date>-mockups-round-<n>.md`, and the next round's asks go into the effort's brief.

## Tools (`tools/mockups/`)
- **Import an export:** `python3 tools/mockups/import_bundle.py <export.html> [...] --round docs/mockups/<effort>/round-<n> --title "<title>"`. Add `--replace-image <hash>` for an image that can't be committed (a stock photo without a licence for a public repo); it becomes a plain placeholder and is listed in `source.json`.
- **Import a folder** (when the design tool hands over plain files: `frames/`, `assets/`, `flows/`): `python3 tools/mockups/import_folder.py <folder or .zip> --round docs/mockups/<effort>/round-<n> --title "<title>"`. Keeps each frame's design note; removes web-font links; refuses scripts and other external URLs.
- **Render:** `python3 tools/mockups/render.py docs/mockups/<effort>/round-<n>` from a terminal (WebKit doesn't start inside Claude's sandbox). Full-size frames go to `renders/frames/` (not committed); a contact sheet per flow to `renders/`.

## Viewing
Open `docs/mockups/index.html` in Safari, or in Claude's built-in browser. Every page opens from disk, with no server and no network.

## Efforts
- **Navigation rework** ([`navigation-rework/`](navigation-rework/README.md)): round 1 imported and reviewed; round 2 coming.
