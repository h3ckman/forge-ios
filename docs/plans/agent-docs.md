# Plan: agent docs, conventions and a docs regroup ([h3ckman/forge-ios#297](https://github.com/h3ckman/forge-ios/issues/297))

**Status:** draft (started 2026-12-16), for Alex's approval; nothing moves until he says yes · **Updated:** 2026-12-16

**Goal:** agent guidance and docs in forge-ios that are fast to find, short, in one obvious place each, and can't drift, without losing anything that works today. `AGENTS.md` is the front door, `CLAUDE.md` imports it, and a root `CONVENTIONS.md` links short topic rulebooks in `docs/conventions/`. The docs are regrouped by lifecycle, then by area. Kept-current docs carry YAML frontmatter, and forge's tools generate `docs/INDEX.md` and `llms.txt` and fail on drift.

This file holds the decisions and the order of work. The detail sits in four companions, because the whole of it would be about twice forge's 300-line limit:
- [`agent-docs/moves.md`](agent-docs/moves.md): the target tree, the move table with what each move edits, sections deleted, plans closed, and forge's files.
- [`agent-docs/schema-and-tools.md`](agent-docs/schema-and-tools.md): the frontmatter schema, the Gallery parser, and forge's generator and checks.
- [`agent-docs/drafts.md`](agent-docs/drafts.md): drafts of `AGENTS.md`, `CLAUDE.md` and `CONVENTIONS.md`.
- [`agent-docs/evidence.md`](agent-docs/evidence.md): the code behind the new Swift and testing rules, three call sites each.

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

Open branches, from `scripts/open-branches.sh` (brief step 0.2, a throwaway) and `gh pr list`, at 2026-12-16 evening:

| Branch | PR | Files it shares with this work | What waits |
|---|---|---|---|
| `feat/runner-control-menu` (#295), 15 ahead of the old `ce71c6d`; contains `fix/phase-0-gate-look` | none yet | `docs/gallery.md` (Try it; #294's other `gallery.md` edits are in the base), `Gallery/Sources/Scenes/**`, `EntryPage/`, `Settings/`, `ForgeUI/Kit/Adaptations.swift`, `CodeBlock.swift`, `Unit.xctestplan` | C, plus B's comment edits in those files, wait for it to merge |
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
- **The Swift rules differ from the brief.** There's no fake `SlicingEngine` (the seam is `PlateSlicing`, so `CLAUDE.md` L42 is wrong). Only 9 of 24 `@unchecked Sendable` name their lock. Two `DispatchQueue` uses aren't Apple-API queues. The app shell writes accessibility ids in lowerCamel and the Gallery in kebab-case. 15 of 24 app view files reach for `.shared`. The conventions lead settled the last three on 2026-12-16: kebab-case dotted ids (the lowerCamel ones get renamed), the strict `@unchecked Sendable` rule, and "views don't use `.shared`". Each gap becomes a tracked issue that comes with PR A. Details and three call sites each: [`evidence.md`](agent-docs/evidence.md).
- **`check.py` details** ([`schema-and-tools.md`](agent-docs/schema-and-tools.md) §7):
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
| E | sections merged, plans closed, deletions in [`moves.md`](agent-docs/moves.md) §3–4 | during Phase 1 | B, decision 5 | coordinator; the lead for anything on the rule pages |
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
   - **Recommended:** an exception for comment-only path edits. B edits them with one scripted replace per path, then proves the diff touches only comments (the command is in [`moves.md`](agent-docs/moves.md) §5) before Phase 1 opens branches in `App/`.
   - Or: leave the `App/` comments for the `docpath` check to list, and let each Phase 1 session fix the ones in files it already touches.
   - Either way, the 36 non-comment lines (project, CI, tools, the Gallery's strings and link) are fixed in the PR that moves the doc.
   - **4b. Renaming the lowerCamel accessibility ids** (the conventions lead's kebab-case call). This is code, not comments, so UO-8's reasoning applies the same way. About 50 lines are in the Gallery and its packages, which UO-8 doesn't cover; only 2 are in `App/`, both in `App/Sources/System/DeveloperSettings.swift` (L120, L134). No test reads an id today: the one UI test finds buttons by label.
     - **Recommended (b):** the rule is written in A. The Gallery's ids are renamed in A's follow-up. Each Phase 1 session renames the `App/` ids in the screens it rebuilds; for the two developer-settings ids, that's whichever session touches Settings.
     - Or (a): A renames all of them now, with a test proving nothing reads them.
5. **The stale plans** ([`moves.md`](agent-docs/moves.md) §4).
   - Confirm the Outcome lines for `create-library-polish`, `navigation-rework`, `navigation-build`, `navigation-rework-mockups` and `mockups-in-repo`. Closing #119 and #129 goes with them.
   - **`snapshot-testing-library.md`:** recommended kept as a draft. The direction was agreed with Alex and simply not started, and nothing since 2026-12-13 says it was dropped. Or dropped, with that as its Outcome.
   - **The mockups skill's stale lines:** recommended that Alex edits them, or that they wait for 12-cleanup, which retires the skill.
6. **D-46.**
   - **Recommended:** amend it to let kept-current docs sit in area folders (`docs/<area>/`, three docs or more), which the regroup needs, and to name `AGENTS.md`, `CONVENTIONS.md` and frontmatter in the layout table. A forge session drafts it and its `docs/README.md` row, before B.
   - Plans stay undeletable; no amendment for that.
   - **The 300-line limit is under review by Alex.** The options: limits by kind (300 for kept-current docs and rulebooks, about 600 for plans, none for reports), 500 everywhere, or keeping 300. Whatever he picks goes into this same D-46 amendment, forge `docs/README.md` rule 6 and `check.py`'s `--max-lines`, in one forge PR. This plan's split into companions follows today's 300.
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

## How we'll know it's done

- Alex approves this plan in his own words, and the plan records his answers with dates.
- `AGENTS.md` is ≤ 80 lines, `CLAUDE.md` ≤ 30 and starts with `@AGENTS.md`, and `CONVENTIONS.md` ≤ 150. Every link resolves, and a new session's `/context` lists `AGENTS.md`.
- Each `docs/conventions/*.md` follows one pattern, is ≤ 250 lines, and ends every rule with `**Check:**`.
- No `.md` sits loose in `docs/` except `README.md`, `INDEX.md` and `roadmap.md`. `check.py --strict` finds nothing, including `docpath`.
- `index.py --check` exits 0 on the branch and 1 on a broken copy. Other Forge repos are unaffected until they opt in.
- After C: Forge and the Gallery build, `Unit` passes, and the Rules tab shows every rule with no YAML in its introduction.
