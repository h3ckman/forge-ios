# Mockups

_Status: importer and renderer built; three rounds of the navigation rework imported ([h3ckman/forge-ios#129](https://github.com/h3ckman/forge-ios/issues/129)) · Updated: 2026-12-22 ([h3ckman/forge-ios#415](https://github.com/h3ckman/forge-ios/issues/415)). Plan, finished: [`plans/done/mockups-in-repo.md`](../plans/done/mockups-in-repo.md)._

Thingforge's design mockups live here as plain HTML: one file per state of a screen, styled from forge's design tokens, opened straight from disk in a browser, and edited like code. No design tool is the source of truth. A round can still go to Figma or Penpot when a canvas is wanted.

## Layout
```
docs/mockups/
  README.md          this page
  index.html         every effort and round, as links
  <effort>/          one folder per piece of work, named like its plan
    README.md        links: plan, brief, reviews, issue
    round-1/         received from a design tool, never edited
      index.html     the boards page: every frame with its title
      <flow>/<frame>.html
      assets/        images, named by content hash
      renders/       a JPEG contact sheet per flow
    round-2/ …
```

## Conventions
- **Received rounds are kept as they came** (unwrapped from the design tool's export into plain HTML) and never edited; changes come back as the next round.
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
- **Navigation rework** ([`navigation-rework/`](navigation-rework/README.md)): rounds 1–3 imported and reviewed, 2026-12-12. Round 3 was the reference for that build. The screens the app shows now are the UI overhaul's rebuilt ones, drawn with the kit, so the reference for how a screen looks is the app itself and the Gallery ([`ui/gallery.md`](../ui/gallery.md), [`ui/screens.md`](../ui/screens.md)), not these rounds.
