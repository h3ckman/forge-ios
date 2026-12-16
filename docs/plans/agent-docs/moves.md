# Agent docs: the move table, what each move edits, and what closes ([h3ckman/forge-ios#297](https://github.com/h3ckman/forge-ios/issues/297))

**Status:** draft, part of [`../agent-docs.md`](../agent-docs.md), for Alex's approval · **Updated:** 2026-12-16

Checked at forge-ios `feat/phase-0c` `ce71c6d` and forge `main` `b0136bc`. Counts come from the commands in §5, not by eye. `mv` means `git mv` in a commit of its own; links and paths are fixed in the next commit.

## 1. Target tree

```text
/        README.md AGENTS.md CLAUDE.md CONVENTIONS.md CONTRIBUTING.md LICENSE llms.txt
docs/
  README.md     the map: short prose + a generated table (scripts/check.sh runs the docs check only when this file exists)
  INDEX.md      generated: every doc, summary, status, updated
  roadmap.md
  conventions/  ui, swiftui, swift, testing, docs        (rulebooks, one pattern)
  app/          overview, navigation, system-surfaces, files-and-ar, size, problem-reports
  features/     discover, create, workspace, ai
  ui/           gallery, components, help-and-tips, snapshot-tests
  guides/       testflight, printing-on-a-real-printer
  store/        unchanged inside (tools read listing.md, privacy-policy.md, screenshots/ by path)
  plans/ plans/done/ reports/ mockups/   unchanged (forge D-46; the mockup tools need the round shape)
```

Six folders replace 18 loose files; a folder only where three docs share it; at most two levels under `docs/` for written docs.

## 2. Moves (old → new)

"Code" counts lines in Swift, the project, workflows, tools and spec that name the old path (§5, command 2). "forge live" counts lines in forge files that aren't frozen (§5, command 3). PR is where it moves.

| Old | New | PR | Code | forge live | What else changes with it |
|---|---|---|---|---|---|
| `docs/ui-rules.md` | `docs/conventions/ui.md` | C | 32 | 10 | `project.pbxproj` L132; `app.yml` L61, L83; the bundle lookups `RulesDocument.swift` L33, `AboutSettings.swift` L78 (the file name becomes `ui.md`); strings `RulesView.swift` L33, `AboutSettings.swift` L43 |
| `docs/swiftui-conventions.md` | `docs/conventions/swiftui.md` | C | 10 | 9 | lint messages `SourceLintTests.swift` L50–69; restated UI-rule wording trimmed to citations |
| `docs/gallery.md` | `docs/ui/gallery.md` | C | 23 | 8 | **`AboutSettings.swift` L10, a live GitHub link** (`…/blob/main/docs/gallery.md`) and L60's string |
| `docs/components.md` | `docs/ui/components.md` | C | 1 | 3 | trimmed to the ForgeUI API reference (§3) |
| `docs/snapshot-tests.md` | `docs/ui/snapshot-tests.md` | B | 16 | 2 | `TestSupport/Snapshot.swift` L8, L16; 12 snapshot suites' comments |
| `docs/ios-app.md` | `docs/app/overview.md` | B | 1 | 4 | `Config/Base.xcconfig` L8; `CONTRIBUTING.md` |
| `docs/app-structure.md` | `docs/app/navigation.md` | B | 1 | 6 | `App/Sources/RootView.swift` L9; forge `tools/github/backlog.json` L380 (a github.com URL) |
| `docs/system-surfaces.md` | `docs/app/system-surfaces.md` | B | 1 | 1 | `spec/print-activity-state.schema.json` L5 |
| `docs/files-and-ar.md` | `docs/app/files-and-ar.md` | B | 1 | 0 | `App/Sources/Projects/SharedImports.swift` L7 |
| `docs/app-size.md` | `docs/app/size.md` | B | 5 | 2 | `app-size.yml` L3; `size_report.py` L276, L314 (text in the PR comment); `strip-frameworks.sh` L9; `Base.xcconfig` L38 |
| `docs/problem-reports.md` | `docs/app/problem-reports.md` | B | 2 | 0 | `tools/diagnostics/README.md` keeps usage only |
| `docs/discover.md` | `docs/features/discover.md` | B | 3 | 0 | three Discover views' comments |
| `docs/create.md` | `docs/features/create.md` | B | 2 | 0 | `CreateView.swift` L24, `FrameRecorderView.swift` L9; content untouched (forge 16 rewrites it) |
| `docs/workspace.md` | `docs/features/workspace.md` | B | 3 | 2 | no rename: forge `16-docs-pass.md` L81 renames it `plate.md` with its rewrite; that line gets the new folder |
| `docs/ai.md` | `docs/features/ai.md` | B | 1 | 0 | `size_report.py` L195 |
| `docs/printing-on-a-real-printer.md` | `docs/guides/printing-on-a-real-printer.md` | B | 0 | 0 | — |
| `docs/app-store-compliance.md` | `docs/store/compliance.md` | B | 0 | 2 | `README.md`, `CONTRIBUTING.md`; forge D-38, roadmap |
| `docs/plate-wgpu-device-gate.md` | `docs/reports/2026-12-13-plate-wgpu-device-gate.md` | B | 0 | 0 | a waived gate is a record; frozen from then on |
| `docs/components.md` L103–119 | `docs/ui/help-and-tips.md` (new) | C | — | — | the "Tips, help and the welcome" section |
| `docs/guides/testflight.md`, `docs/store/*`, `docs/mockups/**`, `docs/reports/**`, `docs/plans/**` | stay | — | — | — | `tools/testflight/preflight.sh` L25 builds a GitHub URL to the guide; the store tools read their files by path |
| `App/Resources/Help/*.md` | stay | — | — | — | file names are `HelpTopic` ids; forge 16 rewrites them |

**Totals.** 103 lines in code, project, CI, tools and spec name a doc that moves (155 lines name any forge-ios doc; 212 name a `docs/*.md` path, the rest being forge's own docs written as `forge docs/…`). 17 of the 103 are in `App/` (7 in `App/Sources`, 10 in `App/Tests`), all comments: that's the UO-8 question. 36 lines are not comments: the project, workflows, tool code and output, lint messages, the Gallery's strings and its link.

**Why C holds four files, not three.** The brief put `gallery.md` and the rule pages in C because open branches edited them. `components.md` joins them: the Gallery entries, the rule pages and it cite each other, and the conventions lead reviews all four.

## 3. Sections deleted (the owner kept)

| Delete | Owner kept |
|---|---|
| `CLAUDE.md`: everything but the import and the Claude-only notes | the owners in the plan's rule table |
| `ios-app.md`: L135–149 packages, L172–177 testing, L94–100 history, the revision counter on L3 | `Packages/README.md`, `conventions/testing.md`, git |
| `app-structure.md` L5–11 ("Where it's going") | the navigation plans, closed with an Outcome |
| `components.md` L16–84 (restates UI rules and the Gallery), L86–101 (adoption history and to-dos) | `conventions/ui.md`, `ui/gallery.md`; open to-dos → an issue |
| `snapshot-tests.md` L43–51 ("as tried") | `plans/snapshot-testing-library.md` |
| `mockups/README.md` and `plans/mockups-in-repo.md`: the duplicate tree, `_shared/`, `working/` (neither exists) | `mockups/README.md` describes what exists |
| `swiftui-conventions.md` text that restates UI rules | cites `UI-n` |
| `tools/diagnostics/README.md` repeat of problem reports | `app/problem-reports.md` |
| `Packages/README.md` rows for `DesignKit`, `HubClient` (no folders) | a "Planned" line (forge `12-cleanup.md` L26 also lists them) |
| `README.md` tab table ("Projects") and license list | "Library" (Alex: fix now); link `Packages/README.md` |

Line numbers are at `d3a2ff1`; the PR re-reads them. No whole file is deleted: plans, decisions and reports never are (forge D-46), and a kept-current doc that ends up empty is the only kind removed, in the commit that moves its content.

## 4. Plans that close (to `plans/done/` with an Outcome line, in PR E)

| Plan | Evidence | Proposed Outcome |
|---|---|---|
| `create-library-polish.md` | #227 closed 2026-12-14 by #228; the survey missed it | Landed in #228 (Create's first parts, Library opens models in one tap, one word per thing) |
| `navigation-rework.md` | #119 open; built in #152–#162 (2026-12-13): five tabs, Library, Search, Create's two goals; round 3 is the reference | The rework is built; what's left is forge's UI overhaul (05–07). #119 closes with it |
| `navigation-build.md` | #119; last commit #226 (2026-12-14) | Same as above |
| `navigation-rework-mockups.md` | the brief for rounds 1–3, all reviewed (`reports/2026-12-12-mockups-round-{1,2,3}.md`) | Finished: three rounds, round 3 the reference |
| `mockups-in-repo.md` | #129 open; importer and renderer built (#120), three rounds imported; forge `00-phase-0.md` L651 has 12-cleanup retire the tools and skill | Built and used for three rounds; retired by forge 12-cleanup. Moving it edits `tools/mockups/import_bundle.py` L13 and the mockups skill, which the sandbox won't let a session write (below) |
| `snapshot-testing-library.md` | #209 open, "not started" since 2026-12-13 | **Alex's:** kept as a draft (recommended: agreed, not started, never dropped) or dropped |

Kept active: `create-camera.md` (#142 open; 27 code comments cite it), `gallery-capture.md` (#233 is closed, but forge 05 Create continues it; its status line needs a refresh, not a move).

**The mockups skill.** `.claude/skills/mockups/SKILL.md` names `_shared/`, `working/`, "the month's log" and the plan's path, all stale. The sandbox denies writes to `.claude/skills/` in a worktree, so PR E can't edit it: the coordinator asks Alex, or it waits for forge 12-cleanup, which retires the skill.

## 5. Commands (run from the worktree root)

```bash
# 1. Docs, status styles, doc-map gaps, long docs (status: bold 23, italic 20, none 22 of 65)
git ls-files '*.md' | grep -vE '(^|/)third_party/|/Fixtures/' | wc -l          # 86; 65 under docs/
# 2. Doc paths named outside docs/, then kept only where the path exists here and isn't prefixed "forge"
git grep -n -o -E 'docs/[A-Za-z0-9/_.-]*\.md' -- '*.swift' '*.pbxproj' '*.xcconfig' '.github/**' 'tools/**' 'spec/**'
# 3. forge's live mentions (forge main): grep for each old path, drop docs/reports/ and docs/plans/done/
git -C ~/Development/forge grep -n -E 'docs/(ui-rules|swiftui-conventions|gallery|components|snapshot-tests|ios-app|app-structure|system-surfaces|workspace|app-size|app-store-compliance)\.md' origin/main
# 4. The docs check (from a worktree, ../forge doesn't resolve: use the absolute path)
python3 ~/Development/forge/tools/docs/check.py . --strict
```

The loops that split the counts by area, kind and in-flight file were throwaway scripts, deleted before the commit; their outputs are in the plan's evidence section.

## 6. forge files to edit (one forge PR per forge-ios PR that moves something)

Live, 18 files, about 43 lines: `README.md`; `docs/architecture.md`, `ui-design.md` (3), `roadmap.md` (3), `research/apple-tutorials.md`, `research/ux-landscape.md`; D-33, D-38, D-63; `design/icons/README.md`; `tools/github/backlog.json`, `tools/metrics/collect.py`; `docs/plans/ui-overhaul/16-docs-pass.md` L76–85 (bare names, and the `workspace.md` → `plate.md` line), `12-cleanup.md` L60; and, **if they're still live when B and C land**, `00-phase-0.md` (13 lines), `phase-0/conventions.md` (5), `phase-0/conventions-sessions.md` (2), `phase-0/gallery.md` (1). Once Phase 0's plans move to forge `plans/done/` they're frozen and keep the old paths, like the nine frozen files (54 mentions) that stay as they are.

Not edited: forge's frozen reports and `plans/done/`. forge's docs check doesn't verify links into sibling repos, so a missed one goes stale rather than failing; the forge PR's grep is the check.
