---
paths:
  - "**/*.md"
---

# forge-ios: the doc rules

**Status:** Current · **Updated:** 2026-12-24

forge-ios follows forge's shared doc rules ([forge `docs/conventions/docs.md`](https://github.com/h3ckman/forge/blob/main/docs/conventions/docs.md)), cited as forge DOC-n: among them area folders of three or more docs (forge DOC-12), names, dated reports, and frozen reports and finished plans. This page restates none of them. It holds only what's particular to this repo: where each kind of doc goes, and the names code depends on. Inside forge-ios, DOC-n means a rule on this page; numbers never change.

## Folders

A doc goes in the folder for its kind; `docs/layout.toml` lists the folders, and forge's docs check holds every doc to them (forge DOC-12, its `folder`, `loose`, `area`, `docpath` and `link` checks).

| Folder | Holds |
|---|---|
| `conventions/` | Rulebooks: UI, SwiftUI, Swift, testing, docs; `conventions/reference/`, each rulebook's examples, reasons and Apple sources, one doc per rulebook |
| `app/` | The app as a whole: navigation, system surfaces, files, size, problem reports |
| `features/` | One doc per feature area: Discover, Create, the plate, AI |
| `ui/` | The kit and the Gallery, help and tips, snapshot tests |
| `guides/` | How-tos for a person at a device or a console |
| `store/` | The App Store: listing, privacy, review notes, compliance (the store tools read these by path) |
| `plans/`, `plans/done/` | Plans with a status line; finished ones with an outcome line |
| `reports/` | Dated, frozen records |
| `mockups/` | Design rounds as plain HTML ([`mockups/README.md`](../mockups/README.md)) |

## Rules

### 1. Names that code reads stay as written
The mockup rounds (`round-<n>/`), `store/`'s files, and `guides/testflight.md` (the TestFlight preflight builds a link to it) keep their names and places.
**Check:** Review; the tools that read them.
