# Agent docs: the frontmatter schema and forge's generator ([h3ckman/forge-ios#297](https://github.com/h3ckman/forge-ios/issues/297))

**Status:** draft, part of [`../agent-docs.md`](../agent-docs.md), for Alex's approval · **Updated:** 2026-12-16

The schema forge-ios pilots (Alex, 2026-12-16: YAML frontmatter here first, written so the other Forge repos adopt it unchanged), and the spec of the forge PR that generates the index and checks it. Checked against forge `tools/docs/check.py` at `b0136bc`.

## 1. Fields

```yaml
---
title: Snapshot tests
summary: "One helper draws each screen's first frame with no sleeps; a screen snapshots only the layout classes it branches at."
status: current
updated: 2026-12-15
issues: [h3ckman/forge-ios#199]
related: [TestSupport/Snapshot.swift, docs/ui/gallery.md]
tags: [testing]
---
```

| Field | Required | Rule |
|---|---|---|
| `title` | yes | The H1's words |
| `summary` | yes | One line, ≤ 200 characters, double-quoted, no links: the takeaway, not the scope. Changes when the conclusion changes |
| `status` | yes | From §2 for the doc's kind; the path decides the kind |
| `updated` | yes | `YYYY-MM-DD`, the day the facts were last checked or changed. A summary-only edit doesn't change it |
| `issues` | when one exists | `h3ckman/<repo>#N` list (forge D-37) |
| `related` | optional | Repo-root paths that exist; checked |
| `tags` | optional, ≤ 2 | From §3 |
| `area` | optional | A package (`PrinterKit`, `ForgeUI`) when the folder doesn't say it |
| `started`, `outcome` | plans | `outcome:` is one line when done |
| `supersedes`, `superseded_by` | plans | Paths, both ends in one commit |

## 2. Status by kind

| Kind (by path) | Values |
|---|---|
| Kept-current: `conventions/`, `app/`, `features/`, `ui/`, `guides/`, `store/`, `roadmap.md` | `draft` → `current`; `stale` (the first body line says why) |
| Plan: `plans/` (not `done/`) | `draft` → `in-progress` → `done`, `superseded`, `dropped` |
| Report, `plans/done/` | none: frozen and untouched (Alex, 2026-12-16) |
| `README.md` index pages | none |

Why these words: `check.py` matches `Status:` case-insensitively with optional `**`/`_` (L45), so `status: done` in YAML still trips its `plan-done` warning (L47, L182), and `outcome:` its outcome check (L46). The existing checks keep working with no change.

## 3. Tags (≤ 2, only when grouping helps)

`ui`, `swiftui`, `kit`, `testing`, `ci`, `release`, `store`, `printers`, `slicing`, `capture`, `ai`, `catalog`, `files`, `accessibility`, `strings`, `privacy`, `licensing`, `performance`, `agents`. A new tag is added to `docs/conventions/docs.md` in the commit that first uses it.

## 4. Which files get it

- **Yes:** every written doc in `docs/conventions/`, `app/`, `features/`, `ui/`, `guides/`, `store/` (not `store/privacy/index.html`), active `plans/` (with their companion folders), `roadmap.md`.
- **No:** root files, `README.md` files, `reports/`, `plans/done/`, `mockups/`, help pages (`App/Resources/Help/`), package and tool READMEs, `.claude/skills` (Claude's own skill frontmatter).
- **`conventions/ui.md`** gets it only with the Gallery parser change (the plan's decision 2). Until then it keeps its `**Status:**` line and sits on the generator's exemption list.
- Moving status into frontmatter deletes the `**Status:**` or `_Status:_` line in the same edit; any prose in it moves to the summary or the first body sentence.

## 5. The Gallery parser (read at `d3a2ff1`)

`Gallery/Sources/Rules/RulesDocument.swift` reads the bundled `ui-rules.md` line by line (L73–91): `# ` is the title, `## ` a topic, `### N.` a rule (the integer before the first dot, L81–85), the last `**Check:**` line the check; any other line before the first topic is the introduction, except one starting `**Status:**` (L88). So:

- **YAML frontmatter** would land in the Rules tab's introduction, `---` lines and all. The fix: skip a leading block from a first-line `---` to the next `---` (about six lines in `init(markdown:)`).
- **No parser unit test exists.** `Gallery/Tests/RegistryTests.swift` L11–21 only checks the bundled page (numbers 1…N without gaps, the seven topic names, text and check on every rule). PR C adds a `RulesDocument` test with a frontmatter fixture.
- **The bundle name follows the file name.** `RulesDocument.swift` L33 and `AboutSettings.swift` L78 look up `forResource: "ui-rules"`. Moving the file to `conventions/ui.md` changes the bundled name to `ui.md`, so PR C changes both lookups (or keeps a `ui-rules.md` name through the project's build phase; the simpler change is the lookup).
- **Strings people see:** `RulesView.swift` L33 (`"… rules · docs/ui-rules.md"`), `AboutSettings.swift` L43 (the rules page) and L60 (the guide), and **`AboutSettings.swift` L10, a live link** to `https://github.com/h3ckman/forge-ios/blob/main/docs/gallery.md`. The survey missed the link: once `gallery.md` moves and reaches `main`, the Gallery's About page opens a 404 unless PR C changes it.
- **Prefixes stay out of headings.** `### UI-22.` would parse as no rule (`Int("UI-22")` is nil); the prefix lives in citations only.

## 6. forge `tools/docs/index.py` (the forge PR)

```text
index.py [REPO_ROOT] [--write | --check]
  --write   regenerate docs/INDEX.md, llms.txt, and the marked blocks in docs/README.md and docs/plans/README.md
  --check   exit 1 if a generated file or block would change
Opt-in: a repo is indexed and checked only when docs/INDEX.md exists.
```

Standard library only, like `check.py`. Parses only the YAML subset §1 allows and fails on anything else; dates stay strings; reads the files git tracks; deterministic output. Tests beside it, run by forge's existing test entry point.

Outputs:
- **`docs/INDEX.md`:** "Generated by ../forge/tools/docs/index.py; don't edit" in its first lines. One table (doc, status, updated, summary), then by folder, by tag, plans in progress, stale.
- **`llms.txt`** at the root (llmstxt.org): H1, a one-line blockquote, H2 sections (Start here, App, Features, UI, Guides, Store, Plans in progress, Packages); each note is the doc's summary; reports get one pointer.
- **`docs/README.md`** keeps its prose; its table sits between `<!-- index:start -->` and `<!-- index:end -->`. The same for `docs/plans/README.md`, which then stops being hand-kept (its plans index check, `check.py` L210–216, keeps passing because the generated block links every plan).

## 7. New checks in forge `tools/docs/check.py` (opt-in, same trigger)

| Kind | Fails or warns when |
|---|---|
| `frontmatter` | a §4 file has no block or it doesn't parse; a required field is missing; a summary is over 200 characters or holds a link |
| `status` (extended) | a value isn't allowed for the path's kind |
| `tag`, `related`, `date` | an unknown tag or more than two; a related path doesn't exist; a date isn't `YYYY-MM-DD` or is in the future |
| `duplicate` | a `**Status:**` line sits beside frontmatter |
| `generated` | `index.py --check` would change something |
| `docpath` | a `docs/**.md` path named in a tracked text file (Swift comments, workflows, tools, spec) doesn't exist in the repo. Paths prefixed `forge` or `../forge` are forge's and skipped |

Two fixes `check.py` needs for frontmatter, found while checking it:
- **The length exemption.** `check.py` L167–168 skips the length check for any doc whose first six lines contain the word "generated". A frontmatter `summary:` that says "generated" (for example, the size report's doc) would silently exempt a hand-written doc. The exemption should read only the first line after the frontmatter, or a `generated: true` field.
- **`docpath` precision.** At `d3a2ff1`, 211 lines in code, CI, tools and spec name a `docs/*.md` path; 153 of them are forge-ios docs, the rest forge's own (`forge docs/ui-design.md`). The check has to tell them apart by the `forge` prefix, or it fails on day one.

`scripts/check.sh` already runs `check.py` (pre-commit `--staged`, the Stop hook, CI through forge's reusable `docs-check.yml@main`), so no protected file changes. If the forge session finds a check can't live in `check.py`, it stops and asks Alex.

**Rollout safety:** forge-ios's `docs-check.yml` calls forge `@main`. The new checks turn on only where `docs/INDEX.md` exists, so the forge PR can merge before PR D without failing forge-ios, forge-android, SlicerKit or ViewportKit.
