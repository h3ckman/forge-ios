# forge-ios: the doc rules

**Status:** Current · **Updated:** 2026-12-16

forge-ios follows forge's shared doc rules ([forge `docs/conventions/docs.md`](https://github.com/h3ckman/forge/blob/main/docs/conventions/docs.md), D-46): one fact in one place, kept-current docs say what's true now, plans finish in `plans/done/`, reports are frozen, American English, and the rest. This page restates none of them. It holds only what's particular to this repo: its folders and its names. Cite a rule as DOC-n; numbers never change.

## Folders

| Folder | Holds |
|---|---|
| `conventions/` | Rulebooks: UI, SwiftUI, Swift, testing, docs |
| `app/` | The app as a whole: navigation, system surfaces, files, size, problem reports |
| `features/` | One doc per feature area: Discover, Create, the Workspace, AI |
| `ui/` | The kit and the Gallery, help and tips, snapshot tests |
| `guides/` | How-tos for a person at a device or a console |
| `store/` | The App Store: listing, privacy, review notes, compliance (the store tools read these by path) |
| `plans/`, `plans/done/` | Plans with a status line; finished ones with an outcome line |
| `reports/` | Dated, frozen records |
| `mockups/` | Design rounds as plain HTML ([`mockups/README.md`](../mockups/README.md)) |

## Rules

### 1. Every doc has a folder
A kept-current doc goes in the folder above that fits what it's about. Only `README.md` (the map) and `roadmap.md` sit at the top of `docs/`.
**Check:** Review; `ls docs/*.md` shows those two.

### 2. A folder needs three docs
A new folder starts once it would hold three docs. Until then, its docs wait in the nearest folder that fits.
**Check:** Review.

### 3. Names are short and plain
Lowercase kebab-case. Dated files are `YYYY-MM-DD-topic.md`. A name doesn't repeat its folder: `app/size.md`, not `app/app-size.md`.
**Check:** Review.

### 4. Rename only to fix a rule
A rename moves every path that names the doc in the same change: links, prose, code comments, the project, CI, tools, and forge.
**Check:** forge's docs check for links; `git grep` for the old path.

### 5. Generated and tool-owned names stay as written
Names a tool reads or writes keep their shape: the mockup rounds (`round-<n>/`), `store/`'s files, `guides/testflight.md` (the TestFlight preflight builds a link to it), generated reports.
**Check:** Review; the tools that read them.

Frontmatter (summary, status, date) on kept-current docs comes in Phase 1, with forge's check.
