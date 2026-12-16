# Plan: agent docs, conventions and a docs regroup ([h3ckman/forge-ios#297](https://github.com/h3ckman/forge-ios/issues/297))

**Status:** draft (started 2026-12-16), for Alex's approval; nothing moves until he says yes · **Updated:** 2026-12-16

**Goal:** agent guidance and docs in forge-ios that are fast to find, short, in one obvious place each, and can't drift, without losing anything that works today. `AGENTS.md` is the front door, `CLAUDE.md` imports it, and a root `CONVENTIONS.md` links short topic rulebooks in `docs/conventions/`. The docs are regrouped by lifecycle, then by area. Kept-current docs carry YAML frontmatter, and forge's tools generate `docs/INDEX.md` and `llms.txt` and fail on drift.

The decisions for Alex come first; the detail for whoever runs a step follows: the moves, the frontmatter schema and forge's generator, drafts of the root files, and the code behind the new rules.

Already decided (Alex, 2026-12-16), so not asked again:
- YAML frontmatter, forge-ios first.
- A root `CONVENTIONS.md` that links concise topic rulebooks in one pattern.
- The first `AGENTS.md` in a Forge repo.
- The generator in forge `tools/docs/`, with its checks in `check.py`.
- Reports and `plans/done/` stay as they are.
- The String Catalog rule isn't narrowed.
- The README's tabs and license list get fixed now.

## Base and what's in flight

**Base:** `feat/ui-overhaul` at `c410296`, tagged `design/baseline`, after #302 merged Phase 0 into it on 2026-12-16. Its tree is the last `feat/phase-0c` tip, `ce71c6d`, and `feat/phase-0c` itself is deleted. The survey was read at `d3a2ff1`. Since then #294 (the Ship gate), #299 (rule 53) and #300 landed; they add `docs/reports/2026-12-16-phase-0-baseline.md` and `tools/contact-sheets/`, and edit four lines of the rule pages. forge is at `main` `b0136bc`, with no open PRs.

Open branches, from `scripts/open-branches.sh` (brief step 0.2, a throwaway) and `gh pr list`, re-checked 2026-12-16 late evening (`feat/ui-overhaul` still `c410296`):

| Branch | PR | Files it shares with this work | What waits |
|---|---|---|---|
| `feat/runner-control-menu` (#295) | #304, open, into `feat/ui-overhaul` | `docs/gallery.md` (the Try It section) and `Gallery/Sources/Scenes/` (`RunnerControl.swift`, `RunnerControlHost.swift`, `ScenesView.swift`) | C waits for it to merge; B's comment edits skip those three files until then |
| `fix/phase-0-gate-a11y` | none (folded into #294) | `docs/swiftui-conventions.md` | nothing: check it's abandoned before C |
| `main` | — | `CLAUDE.md` L75, `app.yml` (#253, not in `feat/ui-overhaul`) | A carries #253's wording of the required-checks line |
| `chore/nil-tint-probe` (#260's probe) | none | its outcome landed as #299 (rule 53, in the base); the lead says rule 53 is settled | nothing |

Every other remote branch with commits ahead was squash-merged (its changes are in the base) or dates from before 2026-12-15.

**Rule for every PR:** a file an open branch changes belongs to that branch until it merges. Each PR fetches and re-runs the check before its first commit and before it pushes.

## Corrections to the brief, found in step 1

- **Code paths.** 103 lines in code, project, CI, tools and spec name a doc that moves (the brief said about 90); 17 of them are in `App/`, all comments. 36 of the 103 aren't comments.
- **A live link.** `Gallery/Sources/Settings/AboutSettings.swift` L10 opens `…/blob/main/docs/gallery.md` in the browser; the survey missed it.
- **The bundle name follows the file name.** Moving `ui-rules.md` to `conventions/ui.md` changes the Gallery's lookups (`forResource: "ui-rules"`, two places), not only the project path.
- **No parser test exists.** No test covers `RulesDocument`'s parsing; `RegistryTests` checks only the bundled page.
- **A missed stale plan.** `create-library-polish.md` is finished: #227 was closed by #228.
- **The regroup needs D-46 changed.** D-46 L12 and forge `docs/README.md` L72 put kept-current docs "at `docs/` top level", so `app/`, `features/` and `ui/` folders need a D-46 amendment (decision 6).
- **Agent files are guarded.** forge's `conventions-sessions.md` L76 and the session rules forbid children to edit `CLAUDE.md` or `AGENTS.md` unless their plan says so, so Alex's approval of this plan is what lets PR A do it (decision 8).
- **The mockups skill can't be edited.** The sandbox won't write `.claude/skills/mockups/SKILL.md` from a worktree, so closing `mockups-in-repo.md` can't fix the skill's stale paths.
- **The Swift rules differ from the brief.** There's no fake `SlicingEngine` (the seam is `PlateSlicing`, so `CLAUDE.md` L42 is wrong). Only 9 of 24 `@unchecked Sendable` name their lock. Two `DispatchQueue` uses aren't Apple-API queues. The app shell writes accessibility ids in lowerCamel and the Gallery in kebab-case. 15 of 24 app view files reach for `.shared`. The conventions lead settled the last three on 2026-12-16: kebab-case dotted ids (the lowerCamel ones get renamed), the strict `@unchecked Sendable` rule, and "views don't use `.shared`". Each gap becomes a tracked issue that comes with PR A. Details and three call sites each: *The code behind the new rules*, below.
- **`check.py` details** (*Frontmatter and forge's generator*, checks, below):
  - Its length exemption trips on the word "generated" in any of a doc's first six lines, and a frontmatter summary would hit it.
  - A `docpath` check has to skip paths written as `forge docs/…`; 57 lines name forge's docs that way.
  - From a worktree, `../forge` doesn't resolve, so the commands use `~/Development/forge`.

## Fit with the UI overhaul

**Where Phase 0 stands.** UO-7 had every Phase 0 PR land in `feat/phase-0c`, which then merges into `feat/ui-overhaul`. That merge happened today (#302), after Alex called the baseline done (UO-8: "Phase 1 starts when Alex calls the baseline done"). So Alex's default, "A, B, D, E into `feat/phase-0c`; C after the gate PR", has no branch left to land on, and decision 1 asks where the PRs go instead.

**Why now is the right window.**
- The moves rename paths that Phase 1's sessions will read in their briefs: `ui-rules.md`, `swiftui-conventions.md`, `gallery.md`, `components.md`. Moving them before the first Phase 1 brief is written costs one forge PR. Moving them during Phase 1 rebases every open session.
- Phase 3 (forge `16-docs-pass.md`, the last wave) rewrites the same docs anyway, and it can rewrite them in their new places.

| PR | What | Lands (recommended) | Waits for | Reviewed by |
|---|---|---|---|---|
| plan | this file and its companions | `feat/ui-overhaul` (the coordinator's call, 2026-12-16) | — | coordinator; Alex approves |
| forge | `tools/docs/index.py`, the `check.py` checks, tests | forge `main`; opt-in, so nothing changes in other repos | Alex's OK of the schema | forge coordinator |
| A | `AGENTS.md`, `CLAUDE.md`, `CONVENTIONS.md`, `conventions/{swift,testing,docs}.md`, README, CONTRIBUTING, `Packages/README.md` | `feat/agent-docs`, before Phase 1's briefs | plan | **Alex** (every session starts here); the conventions lead for the SW and TEST rules |
| B | moves to `app/`, `features/`, `guides/`, `store/`, `ui/snapshot-tests.md`, `reports/`; link and comment paths; one forge PR | `feat/agent-docs`, before Phase 1's briefs | A; `feat/runner-control-menu` for comments in its files | coordinator |
| C | `conventions/ui.md`, `conventions/swiftui.md`, `ui/gallery.md`, `ui/components.md`, `ui/help-and-tips.md`; project, `app.yml`, Gallery lookups, strings, link, parser + test; one forge PR | after B; build Forge and Gallery, run `Unit` | `feat/runner-control-menu`; decision 2. Rule 53 no longer blocks it: the lead called it settled after #299 | **Alex** and the **conventions lead** (it changes the rule pages and what the Gallery shows) |
| D | frontmatter in batches; generated `INDEX.md`, `llms.txt`, README blocks | during Phase 1: it moves no path | forge PR, B | coordinator |
| E | sections merged, plans closed, deletions in *Moves*, below | during Phase 1 | B, decision 5 | coordinator; the lead for anything on the rule pages |
| rollout | a forge issue and a decision draft for forge, forge-android, SlicerKit, ViewportKit | after E | decision 7 | Alex |

A, B, D and E are docs plus comments, so the App workflow doesn't run for them. C changes the project and the Gallery's code, so its session builds Forge and the Gallery and runs the `Unit` plan locally. With UO-9 still in force (speed until Ship), nobody waits on CI.

**What this changes in forge's UI overhaul plans** (in the forge PR that goes with B and C):
- **`16-docs-pass.md` L76–85.** The bare doc names get their new folders. L81 becomes "`features/workspace.md`: renamed `features/plate.md`", so 16 keeps the rename and the rewrite (decision 3's recommendation). Its `CLAUDE.md` bullet (L76) points at `AGENTS.md` and `CONVENTIONS.md`, since `CLAUDE.md` only imports after A.
- **The help pages stay with 16.** `App/Resources/Help/` isn't touched here; L9–36 keep the rewrite of the nine pages and the five new ones. So does the `create.md` rewrite (L79).
- **`12-cleanup.md`.** L60 gets `docs/app/overview.md`. L26's `Packages/README.md` item (`DesignKit`, `HubClient`) and L55's `CLAUDE.md` SwiftData item are done by A, so 12 ticks them rather than doing them twice.
- **`04-words.md`** is unchanged: the per-area String Catalogs (L105) stay its work, and `CONVENTIONS.md` names the gap and links them.
- **`00-phase-0.md`, `phase-0/*.md`.** They name the old paths 21 times. If Phase 0's plans have moved to forge `plans/done/` by the time B and C land, they're frozen and keep them. If not, the forge PR edits them. `conventions.md` L150 defers "`CLAUDE.md`'s Tabs line" to Phase 1, and A removes that line from `CLAUDE.md` (its owner is UI-4), which settles it.

**UO-8 and the comments in `App/`.** Phase 0 is over, but the reason for UO-8 is still there: Phase 1's sessions rebuild `App/` screens. 17 comment lines in `App/` name a doc that B moves: 7 in `App/Sources` (`RootView.swift` L9, `SharedImports.swift` L7, three Discover views, `CreateView.swift` L24, `FrameRecorderView.swift` L9) and 10 in `App/Tests`. Decision 4 asks whether to edit them.

## Steps, in order

| # | Step | Issue | State |
|---|---|---|---|
| 0 | Orient: base, open branches, issue | forge-ios#297 | done |
| 1 | Verify the survey with scripts; stale plans; three call sites per new rule | forge-ios#297 | done |
| 2 | This proposal, as a draft PR; Alex's decisions | forge-ios#297 | in progress |
| 3 | forge: `index.py`, the `check.py` checks, tests | a forge issue, opened with the forge session's brief | not started |
| 4 | PR A: root files and three rulebooks | forge-ios#297 | not started |
| 5 | PR B, plus its forge PR: moves outside the rule pages | forge-ios#297 | not started |
| 6 | PR C, plus its forge PR: the rule pages, the Gallery, the parser | forge-ios#297 | not started |
| 7 | PR D: frontmatter and generated indexes | forge-ios#297 | not started |
| 8 | PR E: consolidation and closed plans | forge-ios#297 | not started |
| 9 | Rollout issue and decision draft in forge | a forge issue | not started |

Each step is one session in its own worktree. The coordinator writes each brief from this plan and the facts it checks that day. A step ends with its commits pushed: those are the refresh points.

## Rule owners after A

Each rule has one owner. Every other place that states it links the owner instead. Line numbers are `CLAUDE.md` at the base.

| Rule | Owner | Taken from |
|---|---|---|
| Tabs, iPhone and iPad, system components, kit first | `conventions/ui.md` UI-1–4 (already there) | `CLAUDE.md` L24–28; README keeps one line |
| How SwiftUI is written | `conventions/swiftui.md` | `CLAUDE.md` L39 |
| Concurrency, `@unchecked Sendable`, queues, accessibility ids, how to write a localized string | `conventions/swift.md` (new) | `CLAUDE.md` L38; written nowhere today |
| Strings in the String Catalog | UI-29, with the gap noted in `CONVENTIONS.md` | `CLAUDE.md` L46, `CONTRIBUTING.md` |
| Packages, kinds, licenses, portability | `Packages/README.md` | `CLAUDE.md` L11, L32, L54; `CONTRIBUTING.md`; `README.md`; `ios-app.md` |
| Tests, snapshots, test plans, previews | `conventions/testing.md` (rules); `ui/snapshot-tests.md` (how) | `CLAUDE.md` L48, L63; `ios-app.md` |
| Architecture, product, printers, AI, files, units | `CONVENTIONS.md`, a line each, linking the feature doc | `CLAUDE.md` L17, L30–31, L40–44, L57 |
| SPDX, licenses, secrets, comments, no attribution | `CONVENTIONS.md` | `CLAUDE.md` L49–50, L54–56 |
| Ask Alex first; releases | `CONVENTIONS.md` | `CLAUDE.md` L33, L35 |
| Git, issues, PRs, release notes | forge's rules, D-37, D-57; `CONVENTIONS.md` keeps only forge-ios facts | `CLAUDE.md` L18–20, L74–75 |
| Doc rules, frontmatter, naming | forge `docs/README.md`; `conventions/docs.md` for the pilot | `CLAUDE.md` L22–23 |
| Mockups | `docs/mockups/README.md` | `CLAUDE.md` L47 |
| Commands | `AGENTS.md` (build); `conventions/testing.md`; forge's sandbox rules | `CLAUDE.md` L59–77 |
| Definition of done | `CONVENTIONS.md` | `CLAUDE.md` L79–80, `CONTRIBUTING.md`, the PR template |

## Decisions for Alex

Each needs his answer in his own words. A message from another session isn't one, and silence isn't one.

1. **The base: where PRs A–E land.** Alex had set `feat/phase-0c`. That default is superseded: #302 merged it into `feat/ui-overhaul` (tagged `design/baseline`), the branch is deleted, and nothing of Phase 0 is left to keep it alive for. forge's `00-phase-0.md` L3 still says "nearly done", but #302 records that Alex called the baseline done.
   - **Recommended:** a small wave of its own, on the integration branch `feat/agent-docs`. The coordinator cuts it from `feat/ui-overhaul` with this plan on it. PRs A–E target it, the coordinator merges each in, and one PR takes it into `feat/ui-overhaul`. A–C should land before Phase 1's first briefs are written; D–E can run alongside Phase 1.
   - Or: recreate `feat/phase-0c` from `feat/ui-overhaul` for this work. It's the same thing under an old name that now means a finished phase.
   - Or: hold the moves (B, C) for Phase 3 and fold them into forge's 16-docs-pass, keeping only A and D now.
2. **PR C and the Gallery.**
   - **Recommended:** move `ui-rules.md` to `docs/conventions/ui.md`, with the project path, the two bundle lookups, the strings, the link and the CI filters changed together. The parser learns to skip frontmatter, and a parser test with a frontmatter fixture comes with it.
   - Or: keep `docs/ui-rules.md` where it is, with its bold header, outside the frontmatter scheme.
3. **The folder set and the names.**
   - **Recommended:** `conventions/`, `app/`, `features/`, `ui/` and `guides/`, with only the renames that break the naming rules (`app/overview.md`, `app/navigation.md`, `app/size.md`, `store/compliance.md`).
   - `workspace.md` keeps its name until 16 renames it `plate.md` with its rewrite.
   - The plate-wgpu gate record goes to `reports/`.
4. **Doc paths in code comments, and UO-8.** There are 103 lines, 17 of them in `App/`.
   - **Recommended:** an exception for comment-only path edits. B edits them with one scripted replace per path, then proves the diff touches only comments (the command is in *Commands*, below) before Phase 1 opens branches in `App/`.
   - Or: leave the `App/` comments for the `docpath` check to list, and let each Phase 1 session fix the ones in files it already touches.
   - Either way, the 36 non-comment lines (project, CI, tools, the Gallery's strings and link) are fixed in the PR that moves the doc.
   - **4b. Renaming the lowerCamel accessibility ids** (the conventions lead's kebab-case call). This is code, not comments, so UO-8's reasoning applies the same way. About 50 lines are in the Gallery and its packages, which UO-8 doesn't cover; only 2 are in `App/`, both in `App/Sources/System/DeveloperSettings.swift` (L120, L134). No test reads an id today: the one UI test finds buttons by label.
     - **Recommended (b):** the rule is written in A. The Gallery's ids are renamed in A's follow-up. Each Phase 1 session renames the `App/` ids in the screens it rebuilds; for the two developer-settings ids, that's whichever session touches Settings.
     - Or (a): A renames all of them now, with a test proving nothing reads them.
5. **The stale plans** (*Moves*, plans that close, below).
   - Confirm the Outcome lines for `create-library-polish`, `navigation-rework`, `navigation-build`, `navigation-rework-mockups` and `mockups-in-repo`. Closing #119 and #129 goes with them.
   - **`snapshot-testing-library.md`:** recommended kept as a draft. The direction was agreed with Alex and simply not started, and nothing since 2026-12-13 says it was dropped. Or dropped, with that as its Outcome.
   - **The mockups skill's stale lines:** recommended that Alex edits them, or that they wait for 12-cleanup, which retires the skill.
6. **D-46.**
   - **Recommended:** amend it to let kept-current docs sit in area folders (`docs/<area>/`, three docs or more), which the regroup needs, and to name `AGENTS.md`, `CONVENTIONS.md` and frontmatter in the layout table. A forge session drafts it and its `docs/README.md` row, before B.
   - Plans stay undeletable; no amendment for that.
   - **The line limit is already decided** (Alex, 2026-12-16; h3ckman/forge#177): about 1000 lines per doc, and the check warns at 700. That forge PR changes forge `docs/README.md` rule 6, D-46, the templates, `check.py` and the installed rules, so this amendment only adds the folders and the layout table's new files.
7. **Rollout.** **Recommended:** after E, one forge issue and a decision draft ("agent docs and frontmatter in every repo") for forge, forge-android, SlicerKit and ViewportKit, each adopting it when it adds `docs/INDEX.md`. Path-scoped agent rules (`.claude/rules/*.md` with `paths:`) come later, through forge's `tools/claude/` layer (D-64), not in this work.
8. **The agent files.** Approving this plan lets PR A's session rewrite `CLAUDE.md` and add `AGENTS.md`, which the session rules otherwise forbid a child. **Recommended:** yes, with Alex reviewing PR A before it merges.
9. **Rule citation prefixes.** One prefix per rulebook, matching its file name, used in prose and citations only. Headings stay `### 52. Title`, so the Gallery's `RulesDocument` and the anchors keep working. Every rulebook keeps its `**Check:**` lines. Where my recommendation and the conventions lead's (#260, 2026-12-16) differ:

   | Rulebook | Mine (the brief's) | The lead's view |
   |---|---|---|
   | `CONVENTIONS.md` | `C` | `C` reads as the C language: say plainly that it means this file, or use `CONV` |
   | `conventions/swiftui.md` / `swift.md` | `SUI` / `SW` | `SUI` beside `SW` is confusing: `SWIFTUI` (or `SUI`) and `SWIFT` |
   | `ui.md`, `testing.md`, `docs.md` | `UI`, `TEST`, `DOC` | agreed |

   **Recommended:** the lead's names, `CONV`, `UI`, `SWIFTUI`, `SWIFT`, `TEST`, `DOC`. They match the file names, and a few extra letters in a citation cost nothing.
   - **Agreed by both:** every current number stays. `ui.md` keeps rules 1–53 as UI-1 to UI-53, and a bare "rule N" in older text means UI-N. That's how the code comments, the Gallery entries' `rules: [...]` arrays, reviews, issues and reports already cite them. A number is never renumbered or reused; a dropped rule stays as "N. Retired, see …".

## Moves

Checked at forge-ios `feat/phase-0c` `ce71c6d` and forge `main` `b0136bc`. Counts come from the commands under *Commands*, not by eye. `mv` means `git mv` in a commit of its own; links and paths are fixed in the next commit.

### Target tree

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

### Moves (old → new)

"Code" counts lines in Swift, the project, workflows, tools and spec that name the old path (*Commands*, 2). "forge live" counts lines in forge files that aren't frozen (§5, command 3). PR is where it moves.

| Old | New | PR | Code | forge live | What else changes with it |
|---|---|---|---|---|---|
| `docs/ui-rules.md` | `docs/conventions/ui.md` | C | 32 | 10 | `project.pbxproj` L132; `app.yml` L61, L83; the bundle lookups `RulesDocument.swift` L33, `AboutSettings.swift` L78 (the file name becomes `ui.md`); strings `RulesView.swift` L33, `AboutSettings.swift` L43 |
| `docs/swiftui-conventions.md` | `docs/conventions/swiftui.md` | C | 10 | 9 | lint messages `SourceLintTests.swift` L50–69; restated UI-rule wording trimmed to citations |
| `docs/gallery.md` | `docs/ui/gallery.md` | C | 23 | 8 | **`AboutSettings.swift` L10, a live GitHub link** (`…/blob/main/docs/gallery.md`) and L60's string |
| `docs/components.md` | `docs/ui/components.md` | C | 1 | 3 | trimmed to the ForgeUI API reference (*Sections deleted*) |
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

### Sections deleted (the owner kept)

| Delete | Owner kept |
|---|---|
| `CLAUDE.md`: everything but the import and the Claude-only notes | the owners in the rule-owner table above |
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

### Plans that close (to `plans/done/` with an Outcome line, in PR E)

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

### forge files to edit (one forge PR per forge-ios PR that moves something)

Live, 18 files, about 43 lines: `README.md`; `docs/architecture.md`, `ui-design.md` (3), `roadmap.md` (3), `research/apple-tutorials.md`, `research/ux-landscape.md`; D-33, D-38, D-63; `design/icons/README.md`; `tools/github/backlog.json`, `tools/metrics/collect.py`; `docs/plans/ui-overhaul/16-docs-pass.md` L76–85 (bare names, and the `workspace.md` → `plate.md` line), `12-cleanup.md` L60; and, **if they're still live when B and C land**, `00-phase-0.md` (13 lines), `phase-0/conventions.md` (5), `phase-0/conventions-sessions.md` (2), `phase-0/gallery.md` (1). Once Phase 0's plans move to forge `plans/done/` they're frozen and keep the old paths, like the nine frozen files (54 mentions) that stay as they are.

Not edited: forge's frozen reports and `plans/done/`. forge's docs check doesn't verify links into sibling repos, so a missed one goes stale rather than failing; the forge PR's grep is the check.

## Frontmatter and forge's generator

The schema forge-ios pilots (Alex, 2026-12-16: YAML frontmatter here first, written so the other Forge repos adopt it unchanged), and the spec of the forge PR that generates the index and checks it. Checked against forge `tools/docs/check.py` at `b0136bc`.

### Fields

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
| `status` | yes | From *Status by kind*; the path decides the kind |
| `updated` | yes | `YYYY-MM-DD`, the day the facts were last checked or changed. A summary-only edit doesn't change it |
| `issues` | when one exists | `h3ckman/<repo>#N` list (forge D-37) |
| `related` | optional | Repo-root paths that exist; checked |
| `tags` | optional, ≤ 2 | From *Tags* |
| `area` | optional | A package (`PrinterKit`, `ForgeUI`) when the folder doesn't say it |
| `started`, `outcome` | plans | `outcome:` is one line when done |
| `supersedes`, `superseded_by` | plans | Paths, both ends in one commit |

### Status by kind

| Kind (by path) | Values |
|---|---|
| Kept-current: `conventions/`, `app/`, `features/`, `ui/`, `guides/`, `store/`, `roadmap.md` | `draft` → `current`; `stale` (the first body line says why) |
| Plan: `plans/` (not `done/`) | `draft` → `in-progress` → `done`, `superseded`, `dropped` |
| Report, `plans/done/` | none: frozen and untouched (Alex, 2026-12-16) |
| `README.md` index pages | none |

Why these words: `check.py` matches `Status:` case-insensitively with optional `**`/`_` (L45), so `status: done` in YAML still trips its `plan-done` warning (L47, L182), and `outcome:` its outcome check (L46). The existing checks keep working with no change.

### Tags (≤ 2, only when grouping helps)

`ui`, `swiftui`, `kit`, `testing`, `ci`, `release`, `store`, `printers`, `slicing`, `capture`, `ai`, `catalog`, `files`, `accessibility`, `strings`, `privacy`, `licensing`, `performance`, `agents`. A new tag is added to `docs/conventions/docs.md` in the commit that first uses it.

### Which files get it

- **Yes:** every written doc in `docs/conventions/`, `app/`, `features/`, `ui/`, `guides/`, `store/` (not `store/privacy/index.html`), active `plans/` (with their companion folders), `roadmap.md`.
- **No:** root files, `README.md` files, `reports/`, `plans/done/`, `mockups/`, help pages (`App/Resources/Help/`), package and tool READMEs, `.claude/skills` (Claude's own skill frontmatter).
- **`conventions/ui.md`** gets it only with the Gallery parser change (decision 2). Until then it keeps its `**Status:**` line and sits on the generator's exemption list.
- Moving status into frontmatter deletes the `**Status:**` or `_Status:_` line in the same edit; any prose in it moves to the summary or the first body sentence.

### The Gallery parser (read at `d3a2ff1`)

`Gallery/Sources/Rules/RulesDocument.swift` reads the bundled `ui-rules.md` line by line (L73–91): `# ` is the title, `## ` a topic, `### N.` a rule (the integer before the first dot, L81–85), the last `**Check:**` line the check; any other line before the first topic is the introduction, except one starting `**Status:**` (L88). So:

- **YAML frontmatter** would land in the Rules tab's introduction, `---` lines and all. The fix: skip a leading block from a first-line `---` to the next `---` (about six lines in `init(markdown:)`).
- **No parser unit test exists.** `Gallery/Tests/RegistryTests.swift` L11–21 only checks the bundled page (numbers 1…N without gaps, the seven topic names, text and check on every rule). PR C adds a `RulesDocument` test with a frontmatter fixture.
- **The bundle name follows the file name.** `RulesDocument.swift` L33 and `AboutSettings.swift` L78 look up `forResource: "ui-rules"`. Moving the file to `conventions/ui.md` changes the bundled name to `ui.md`, so PR C changes both lookups (or keeps a `ui-rules.md` name through the project's build phase; the simpler change is the lookup).
- **Strings people see:** `RulesView.swift` L33 (`"… rules · docs/ui-rules.md"`), `AboutSettings.swift` L43 (the rules page) and L60 (the guide), and **`AboutSettings.swift` L10, a live link** to `https://github.com/h3ckman/forge-ios/blob/main/docs/gallery.md`. The survey missed the link: once `gallery.md` moves and reaches `main`, the Gallery's About page opens a 404 unless PR C changes it.
- **Prefixes stay out of headings.** `### UI-22.` would parse as no rule (`Int("UI-22")` is nil); the prefix lives in citations only.

### forge `tools/docs/index.py` (the forge PR)

```text
index.py [REPO_ROOT] [--write | --check]
  --write   regenerate docs/INDEX.md, llms.txt, and the marked blocks in docs/README.md and docs/plans/README.md
  --check   exit 1 if a generated file or block would change
Opt-in: a repo is indexed and checked only when docs/INDEX.md exists.
```

Standard library only, like `check.py`. Parses only the YAML subset under *Fields* allows and fails on anything else; dates stay strings; reads the files git tracks; deterministic output. Tests beside it, run by forge's existing test entry point.

Outputs:
- **`docs/INDEX.md`:** "Generated by ../forge/tools/docs/index.py; don't edit" in its first lines. One table (doc, status, updated, summary), then by folder, by tag, plans in progress, stale.
- **`llms.txt`** at the root (llmstxt.org): H1, a one-line blockquote, H2 sections (Start here, App, Features, UI, Guides, Store, Plans in progress, Packages); each note is the doc's summary; reports get one pointer.
- **`docs/README.md`** keeps its prose; its table sits between `<!-- index:start -->` and `<!-- index:end -->`. The same for `docs/plans/README.md`, which then stops being hand-kept (its plans index check, `check.py` L210–216, keeps passing because the generated block links every plan).

### New checks in forge `tools/docs/check.py` (opt-in, same trigger)

| Kind | Fails or warns when |
|---|---|
| `frontmatter` | a file that needs one (*Which files get it*) has no block or it doesn't parse; a required field is missing; a summary is over 200 characters or holds a link |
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

## Drafts of the root files

Drafts for PR A. They're proposals: wording changes when PR A is written against the newest base, but the shape, size and owners below are what Alex approves. Plain text, not rendered here as links, so the docs check doesn't treat paths that don't exist yet as broken.

### `AGENTS.md` (new, ≤ 80 lines)

Every agent's front door. Plain Markdown; tools other than Claude read it directly, Claude through `CLAUDE.md`'s import. It links; it imports nothing.

```markdown
# Agent guide: forge-ios

Thingforge for iPhone and iPad: SwiftUI, iOS 27, Swift 6. The plan and decisions for every Forge repo are in ../forge/docs (clone forge beside this repo). The rules for this repo: CONVENTIONS.md.

## Fast start
1. This file, then CONVENTIONS.md.
2. The rulebook for what you touch: UI docs/conventions/ui.md · SwiftUI docs/conventions/swiftui.md · Swift docs/conventions/swift.md · tests docs/conventions/testing.md · docs docs/conventions/docs.md.
3. Find a doc: rg -l <term> docs, then read its first 12 lines (frontmatter: summary, status, updated). docs/INDEX.md lists every doc.
4. Your task's plan (docs/plans/) and its issue.

## Hard rules
- Ask Alex first: C-9 in CONVENTIONS.md (printer, firmware, paid APIs, TestFlight and the App Store, anything public).
- Never weaken a check. scripts/check.sh, scripts/check.repo.sh and .githooks/ are forge's and protected.
- No secrets, signing identity or network details anywhere; keys in the Keychain only.
- SPDX line first in every source file; MPL-2.0 packages never contain AGPL code (Packages/README.md).
- No Claude attribution in commits or PRs.

## Where things live
| What | Where |
|---|---|
| Repo rules, topic rulebooks | CONVENTIONS.md, docs/conventions/ |
| The whole app: overview, navigation, system surfaces, files, size | docs/app/ |
| Each feature: Discover, Create, Workspace, AI | docs/features/ |
| The kit, the Gallery, snapshot tests | docs/ui/ |
| How-tos | docs/guides/ |
| App Store material | docs/store/ |
| Packages, their kinds and licenses | Packages/README.md |
| Every doc with its summary and status | docs/INDEX.md (generated) |
| Plans, frozen reports | docs/plans/, docs/reports/ |
| Doc rules, templates, decisions | ../forge/docs/README.md, ../forge/docs/templates/, ../forge/docs/decisions/ |

## Commands
- Build: xcodebuild -project Forge.xcodeproj -scheme Forge -destination 'generic/platform=iOS Simulator' build
- Tests, the Gallery, package tests, the repo check: docs/conventions/testing.md.

## Done means
C-20 in CONVENTIONS.md.
```

### `CLAUDE.md` (≤ 30 lines)

Claude Code reads `AGENTS.md` by itself only when no `CLAUDE.md` exists, so `CLAUDE.md` stays and imports it. The `@` line sits outside any code block; no symlink, no `CLAUDE.local.md`.

```markdown
# CLAUDE.md

@AGENTS.md

## Claude Code only
- Start with /kickoff from forge (../forge/.claude/skills/kickoff/SKILL.md).
- Session rules come from forge, installed in ~/.claude/rules/: worktrees, branches and PRs; commands in the sandbox; plan and docs passes; coordinating sessions.
- In the sandbox, run xcodebuild and swift as plain commands: no cd before, no redirect after; point them at paths (-project <path>, --package-path <path>).
- The Gallery's shaders need Apple's Metal toolchain once per Mac: xcodebuild -downloadComponent MetalToolchain.
- Skills: mockups (.claude/skills/mockups), track-work (forge).
```

Every other line of today's `CLAUDE.md` goes to the owner in the rule-owner table above. PR A carries `main`'s newer wording of the required-checks line (h3ckman/forge-ios#253), which `feat/phase-0c` doesn't have yet, so the two branches agree when the umbrella branch reaches `main`.

### `CONVENTIONS.md` (new, ≤ 150 lines)

The rulebook. `ui-rules.md`'s shape: stable numbers never reused, a short rule, a `**Check:**` line. Root rules are one or two lines; detail lives in the topic rulebook or the owner a rule links. A section exists only if it holds a rule no other page owns.

```markdown
# Conventions

The rules for forge-ios, for people and agents. AGENTS.md is the front door; this is the rulebook. One rule, one place: where another page owns a rule, the line here links it. Numbers never change; a retired rule keeps its number and says so. Cite as C-n here, and UI-n, SUI-n, SW-n, TEST-n, DOC-n in the topic rulebooks.

## Topic rulebooks
| Prefix | Rulebook | Read it when you touch |
|---|---|---|
| UI | docs/conventions/ui.md | screens, ForgeUI, the Gallery |
| SUI | docs/conventions/swiftui.md | SwiftUI code |
| SW | docs/conventions/swift.md | any .swift file, Package.swift |
| TEST | docs/conventions/testing.md | tests, snapshots, test plans |
| DOC | docs/conventions/docs.md | any .md file |

## Repos and packages
### 1. One app repo; slicing lives in SlicerKit, the plan in forge
### 2. SlicerKit by published release only; Forge-dev.xcworkspace for work across both
## Architecture
### 3. Only the app target imports engine packages; everything else sees any SlicingEngine
### 4. Portable packages use Foundation and Swift concurrency only (the portable.yml matrix is the list)
### 5. The UI asks for capabilities, never for a connector type
### 6. No slicer setting names in app code
## Product
### 7. Use as much or as little as you want (forge D-36)
### 8. On device and private by default (forge D-24)
## Printers and safety
### 9. Ask first (today's "Ask Alex before" and "Releases")
### 10. Remote starts go through preflight; E-stop is printer.emergency_stop only
## AI
### 11. Features are instruction sets from forge ai/; a model proposes, the app checks, the person decides
## Projects and files
### 12. Thingforge never moves, renames or deletes the user's files (forge D-12)
## Strings
### 13. User-facing text in the String Catalog (UI-29); App, Gallery and Extensions have no catalog yet: forge 04-words adds one per area
## Licensing and hygiene
### 14. SPDX first; MPL packages never hold AGPL code (Packages/README.md owns the list)
### 15. No secrets, signing identity or network details; Keychain only; gitleaks runs in the check
### 16. Comments say how it is and why, or nothing
### 17. Millimeters and Z-up inside; convert Object Capture output before writing STL
## Git, issues, PRs
### 18. Forge's rules (forge D-37, D-57, ~/.claude/rules); here only: required checks, skip-snapshots, Unit vs Forge plan
## Agents
### 19. Grep, read the frontmatter, open 1–3 files; one fact, one place; generated indexes only
## Done
### 20. Definition of done
```

Each `###` gets one or two lines and a `**Check:**`. Numbers above are the draft's; PR A fixes them, and from then on they never change. The section names follow the brief's twelve groups, folded where a group held one rule.

## The code behind the new rules

What `docs/conventions/swift.md` and `testing.md` would write down, checked in the code at `d3a2ff1` (699 Swift files), with three call sites per rule. Where the code disagrees with the brief, the code wins and the row says so. Convention calls are the conventions lead's (#260), not Alex's; its three calls of 2026-12-16 are recorded in the rows below, and it reviews the SWIFT and TEST rules in PR A. Two follow-up issues come with PR A: the 15 `@unchecked Sendable` without a comment, and the 15 view files that use `.shared`.

### Swift (SW)

| Rule | Count | Call sites | Note |
|---|---|---|---|
| UI models are `@MainActor @Observable final class` | 45 of 45 | `App/Sources/Printer/PrinterStore.swift:10`; `Packages/CaptureKit/Sources/CaptureKit/LiveCamera.swift:22`; `Gallery/Sources/Shell/GalleryRoot.swift:153` | The brief said 45 of 46; the 46th match is a lint string. Attribute order varies (Gallery writes `@Observable @MainActor`); the rule doesn't care |
| Heavy work leaves the main actor with `Sendable` values; the result is assigned back on main after `await …value` | 52 `Task.detached` (9 not awaited) | `App/Sources/Create/ScanModelSession.swift:357`; `Packages/ModelViewer/Sources/ModelViewer/Canvas/CanvasScene.swift:158`; `Packages/CaptureKit/Sources/CaptureKit/ARCamera.swift:166` | `await MainActor.run` appears 7 times; assigning after `await` is the norm |
| `MainActor.assumeIsolated` only in callbacks Apple delivers on main | 12 | `App/Sources/Projects/ProjectsStore.swift:66`; `Packages/CaptureKit/Sources/CaptureKit/ARCamera.swift:399`; `Packages/CatalogKit/Sources/CatalogKitApple/SiteSignInApple.swift:92` | All 12 fit |
| `@unchecked Sendable` names its lock, queue or reason in a comment | 9 of 24 do | `Packages/CaptureKit/Sources/CaptureKit/PhotoCamera.swift:191`; `App/Sources/Printer/BonjourPrinterDiscovery.swift:33`; `Packages/PrinterKit/Sources/PrinterKit/Transport/URLSessionTransport.swift:39` | 14 don't, plus 1 borderline (`ProjectStore/FolderAccess.swift:136`): 11 hold an `NSLock` no comment names (8 in tests), 2 hold only `let`s, 1 (`CatalogKitTests.swift:360`, `Clock`) has neither. **Lead's call (2026-12-16):** the strict rule now, because `@unchecked` switches off the compiler's race check and the comment is what a reviewer checks instead. The 15 go in one issue, each with a real look at its synchronization. Check: grep for `@unchecked Sendable` with no comment on the line above |
| `DispatchQueue` only where an Apple API wants a queue, or a private serial queue for blocking I/O | 8 | `BonjourPrinterDiscovery.swift:34` (Network); `CaptureKit/CaptureControls.swift:44` (AVFoundation); `CaptureKit/PhotoCamera.swift:196` (AVFoundation) | The brief said "all such"; two aren't: `ARFrameRecorder.swift:121` (file I/O) and `Gallery/Sources/Shell/GalleryPerformance.swift:111` (`main.async` to the next run-loop turn). The rule's wording covers the first; the second goes to the lead in PR A's review |
| Swift 6 mode, complete checking, no default isolation, so `@MainActor` is written | — | `Config/Base.xcconfig:24–25` | No default-isolation setting anywhere; 11 of 13 packages declare `.v6`; tools versions 6.0–6.4 |
| Accessibility ids: stable, never localized, dotted | 762 (760 in the Gallery) | `App/Sources/System/DeveloperSettings.swift:120` (`developer.motionSpeed`); `Gallery/Sources/Browse/BrowseView.swift:135`; `Gallery/Sources/Registry/EntryContext.swift:20` (`context.id`) | **The style is split:** the app shell writes lowerCamel segments (`browse.seeAll`), the Gallery kebab-case (`kit.icon-tile`, 104 of 619 `context.id` parts). Three undotted (`Registry.swift:56` `environment-bar`). **Lead's call (2026-12-16):** a dotted path of kebab-case segments, `<area>.<element>[.<detail>]` (`browse.see-all.models`). Entry ids are kebab and double as snapshot file names. No UI test reads an identifier yet, so the lowerCamel ones are renamed in PR A or a small follow-up, listed in its PR. Check: grep for `accessibilityIdentifier("…[A-Z]` and `context.id("…[A-Z]` |
| Strings: the English text is the key; `String(localized:comment:)` outside views; `bundle: .module` in packages | 717 `String(localized:`, 78 with `comment:`; 361 `bundle: .module` | `App/Sources/ForgeApp.swift:29`; `Packages/ForgeUI/Sources/ForgeUI/Components/PrinterStateBadge.swift:18`; `Packages/ModelViewer/Sources/ModelViewer/Canvas/PlateCanvas.swift:39` | Only 4 `.xcstrings`, all in packages; App, Gallery and Extensions have none (Alex: rule stays; forge 04-words L105 adds them). Only 11 of App's 530 calls carry a comment |

### Testing (TEST)

| Rule | Count | Call sites | Note |
|---|---|---|---|
| Swift Testing everywhere; XCTest only for UI tests | 104 files vs 1 | `App/UITests/StoreScreenshots.swift:20` (the XCTest one); `Packages/PrinterKit/Tests/PrinterKitTests/ConformanceTests.swift:18`; `Gallery/Tests/RegistryTests.swift:8` | 889 `@Test` |
| Fakes at seams | — | `App/Tests/SlicingTests.swift:217` (`FakeSlicer: PlateSlicing`); `Packages/PrinterKit/Sources/PrinterKitConformance/ReplayServer.swift:7`; `Packages/PrinterKit/Tests/PrinterKitTests/Support/Mocks.swift:87` (`MockTransport`), `:141` (`MockHTTPClient`) | **There is no fake `SlicingEngine`.** `CLAUDE.md` L42 says tests use one; the seam is `PlateSlicing` one level up. The rulebook says what's true |
| A new snapshot suite goes in `Unit.xctestplan`'s `skippedTests` | — | `CLAUDE.md` L63 | Moves to TEST unchanged |
| A rule a script can decide becomes a source-lint test, with an allowlist that only shrinks | 3 tests | `Gallery/Tests/SourceLintTests.swift:10, 14, 18`; `Gallery/Tests/LintAllowlist.swift` | The lint scans only `Packages/ForgeUI/Sources` and `Gallery/Sources` (L101), not `App/`. Extending it is Phase 1's (the app's checks wait for it, forge `phase-0/conventions.md` L7) |
| Previews at every layout class | 3 of 24 `App/Sources/**/*View.swift` hold a `#Preview`; 95 in 14 files, mostly `*Previews.swift` | `App/Sources/Workspace/WorkspacePreviews.swift`; `App/Sources/Discover/DiscoverView.swift:288` | `swiftui-conventions.md` says app screens catch up in Phase 1 (decision C8); the rulebook keeps that note |

### Architecture lines for `CONVENTIONS.md`

| Rule | What the code shows |
|---|---|
| Only the app target imports engine packages | `App/Sources/Slicing/SlicerEngines.swift:9` is the one engine; the rest hold `any SlicingEngine` (`EngineSlicer.swift:14`) |
| Portable packages: Foundation and concurrency only | `portable.yml` L56 builds 7 (ProjectFormat, PrinterKit, ForgeTokens, ForgeAI, MeshKit, CatalogKit, Diagnostics). `CLAUDE.md` L32 lists 5 and names `ForgeCore`, which holds only a `LICENSE` |
| Views don't reach for `.shared` | **Not true today:** 15 of 24 `App/Sources/**/*View.swift` files do (29 lines, e.g. `DiscoverView.swift:14`, `RootView.swift:214`). **Lead's call (2026-12-16):** it's the rule, as Apple teaches it (dependencies through the environment or `init`, which keeps previews and snapshots deterministic). The 15 files go in one issue for Phase 1's screen rebuilds; no status in the rulebook. Check: review, and a grep for `\.shared` in view files against that issue's list |
| SPDX first | 699 of 699; the 13 `Package.swift` files carry it on line 2, after `// swift-tools-version:` |
| Which packages are MPL-2.0 | 10 `Packages/*/LICENSE` files; `Packages/README.md` matches; `CLAUDE.md` lists 7, `README.md` and `CONTRIBUTING.md` 5 |

## Commands

Run from the worktree root.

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

The loops that split the counts by area, kind and in-flight file were throwaway scripts, deleted before the commit; their outputs are in this plan.

The Swift counts:

```bash
git grep -nE '@Observable' -- '*.swift'                    # then drop comments and the lint string
git grep -n 'Task\.detached' -- '*.swift'
git grep -n -B3 -A3 '@unchecked Sendable' -- '*.swift'
git grep -n 'DispatchQueue' -- '*.swift'
git grep -c '\.accessibilityIdentifier(' -- '*.swift'
git grep -oE 'String\(localized:' -- '*.swift'; git ls-files '*.xcstrings'
git grep -lE '^import (Testing|XCTest)' -- '*.swift'
```

## How we'll know it's done

- Alex approves this plan in his own words, and the plan records his answers with dates.
- `AGENTS.md` is ≤ 80 lines, `CLAUDE.md` ≤ 30 and starts with `@AGENTS.md`, and `CONVENTIONS.md` ≤ 150. Every link resolves, and a new session's `/context` lists `AGENTS.md`.
- Each `docs/conventions/*.md` follows one pattern, is ≤ 400 lines, and ends every rule with `**Check:**`. Past 400, it splits by topic.
- **Why these caps sit under forge's limit** of about 1000 lines (a warning at 700, h3ckman/forge#177):
  - The root files are loaded into every session's context, so they keep their caps: `AGENTS.md` ≤ 80, `CLAUDE.md` ≤ 30, `CONVENTIONS.md` ≤ 150.
  - A rulebook is read whole whenever its topic is touched. The brief's 250 is already too tight: `ui-rules.md` is 256 lines with 53 rules and grows a rule at a time. What keeps a rulebook cheap is each rule's shape (≤ 3 lines of text, a `**Check:**`), so the cap rises to 400 instead of following forge's 700.
- No `.md` sits loose in `docs/` except `README.md`, `INDEX.md` and `roadmap.md`. `check.py --strict` finds nothing, including `docpath`.
- `index.py --check` exits 0 on the branch and 1 on a broken copy. Other Forge repos are unaffected until they opt in.
- After C: Forge and the Gallery build, `Unit` passes, and the Rules tab shows every rule with no YAML in its introduction.
