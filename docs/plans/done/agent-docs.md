# Plan: an agent front door, rulebooks in docs/conventions, and a docs regroup ([h3ckman/forge-ios#297](https://github.com/h3ckman/forge-ios/issues/297))

**Status:** done (2026-12-17) · **Updated:** 2026-12-17

**Outcome:** landed in [#303](https://github.com/h3ckman/forge-ios/pull/303) on `feat/ui-overhaul`: `AGENTS.md`, `CONVENTIONS.md`, the rulebooks in `docs/conventions/` and the docs regroup. What's left is tracked in issues: the debt in [#305](https://github.com/h3ckman/forge-ios/issues/305), [#307](https://github.com/h3ckman/forge-ios/issues/307) and [#308](https://github.com/h3ckman/forge-ios/issues/308); the follow-ups [#309](https://github.com/h3ckman/forge-ios/issues/309) and [#310](https://github.com/h3ckman/forge-ios/issues/310); the other repos' rollout and [#297](https://github.com/h3ckman/forge-ios/issues/297)'s close-out with the director. The `swiftui.md` split came after, in [#320](https://github.com/h3ckman/forge-ios/issues/320).

**Goal:** agent guidance and docs in forge-ios that are fast to find, short, in one obvious place each, and can't drift, without breaking anything that works today. One PR, #303, delivers it; forge and forge-android get one PR each.

## What lands

- **A front door.**
  - `AGENTS.md` is the start for every agent, and `CLAUDE.md` imports it.
  - `CONVENTIONS.md` is the one index of rulebooks.
  - `README.md` and `CONTRIBUTING.md` are cut down to what people need, with links.
- **Rulebooks in `docs/conventions/`,** all in one pattern (`### N. Title`, a short rule, a `**Check:**` line):
  - `ui.md` and `swiftui.md`, moved from `docs/ui-rules.md` and `docs/swiftui-conventions.md`;
  - `swift.md` and `testing.md`, new, for rules written nowhere today;
  - `docs.md`, new: forge-ios's own doc rules, linking forge's shared ones.
- **The docs regroup** into `app/`, `features/`, `ui/` and `guides/`. Alex: "Let's rip off the bandaid." Every path in code comments, the project, CI, tools, forge and forge-android follows the files.
- **`docs/README.md` as a map:** what each folder holds and where to start, with no rules in it.
- **The fixes the survey found:**
  - the license list;
  - the tab names;
  - the missing packages;
  - `CLAUDE.md`'s wrong slicing seam (there's no fake `SlicingEngine`; the tests fake `PlateSlicing`).
- **The consolidation:**
  - duplicated sections cut, with the owner kept and linked;
  - five finished plans moved to `plans/done/` with Outcomes;
  - issues for the code that doesn't follow the new Swift rules yet.

**Later, not in this PR:** slim frontmatter (summary, status, date) on kept-current docs, with forge's check, during Phase 1. **Cut:** a generated `docs/INDEX.md` and `llms.txt`.

## Decided

Alex, 2026-12-16:
1. The front door goes in before Phase 1's briefs are written.
2. The two rule pages move, with the Gallery's parser change, a parser test, forge's link updates and the conventions lead's review.
3. Frontmatter comes later, in Phase 1.
4. The folder regroup goes in now.
5. The doc conventions move to `docs/conventions/docs.md`, and `docs/README.md` becomes a "find my way around" map.
6. One PR in forge-ios, and one in each other repo touched.
7. Every session runs at Medium effort and has a role.
8. Tidiness matters: Alex reads these docs.
9. Nothing breaks: CI, the app and the Gallery, the Gallery's rules engine, forge's docs check, and the Claude rules and hooks.

**Defaults, taken unless Alex says otherwise.** They were recommended in this plan's first draft and agreed by the conventions lead.

| Topic | Default |
|---|---|
| Rule prefixes | `CONV`, `UI`, `SWIFTUI`, `SWIFT`, `TEST`, `DOC`, in prose and citations only. Headings stay `### 52. Title`. Every number stays; none is reused; a bare "rule N" in older text means UI-N |
| Accessibility ids | A dotted path of kebab-case segments (`browse.see-all.models`). The rule goes in now. The Gallery's ids are renamed in a follow-up issue, and the 2 in `App/` in Phase 1 |
| Strict rules with tracked debt | `@unchecked Sendable` names its lock, queue or reason in a comment (15 sites don't yet); views don't use `.shared` (15 app view files do). One issue each |
| Stale plans | Five close with Outcomes; `snapshot-testing-library.md` stays a draft |
| The mockups skill's stale lines | Left for forge's `12-cleanup`, which retires the skill (the sandbox can't write `.claude/skills/`) |
| `CLAUDE.md` and `AGENTS.md` | This plan lets `Engineer · Front door` write them; Alex reviews the PR |

**Also decided (Alex, 2026-12-16, "Yes, include them"):** the comment-only doc-path edits in `App/` (17 lines) are in, with proof that the diff touches only comments.

**Folded in (Alex, 2026-12-16):** a roles kit in forge, so the roles outlive this effort. It's in the same forge PR; see *forge and forge-android*.

**Still open with Alex:** only a change to a default above, if he wants one.

## Base and branches

- **#303** is `docs/agent-docs` into `feat/ui-overhaul`, and it's this effort's integration branch. It's at `feat/ui-overhaul` `4e871c2` (#304 merged in), plus this plan.
- Every engineer cuts a branch from it, pushes to that branch, and the manager merges it in. Nothing merges into `feat/ui-overhaul` except #303, and the director merges it.
- **No open branch** in forge-ios owns a file this work touches (checked 2026-12-16 with `gh pr list` and the open-branch script). forge is at `main` `d7d28d1`, with #178 raising the doc limit to about 1000 lines and the check's warning to 700.
- **Merge order:**
  1. forge's PR, once Alex has approved the roles kit;
  2. Alex runs `./tools/claude/install.sh`, and the director confirms `install.sh --check`;
  3. #303, so forge-ios's links into forge resolve;
  4. forge-android's one-line fix.

  From then on, children start through the `start-child` skill.
- **CI:** PRs into `feat/ui-overhaul` run no App workflow (#253). The checks are local and listed under *Verification*.

## The team

Every session runs at Medium effort, in its own worktree, and its brief opens with **Your role**. Titles name the role first, then a keyword. Briefs are kept in `~/.claude/briefs/forge-ios-agent-docs/`.

| Role | Session | Does |
|---|---|---|
| Director | `Thingforge · Director` | Sets direction with Alex, grants build slots across efforts, reviews and merges the PRs, makes the forge-android fix |
| Manager | `Manager · Agent docs` | Owns this plan and #303, writes the briefs, starts the children, merges their branches, routes reviews, tracks #297, reports to the director |
| Engineer | `Engineer · Moves`, `· Front door`, `· Docs content`, `· Code paths`, `· forge rules`, `· Roles kit`, `· Docs check` | Builds one deliverable on files it alone owns, runs its checks, reports to the manager |
| Verifier | `Verifier · Agent docs` | Runs every check below on the combined branch; reports pass or fail with evidence; fixes nothing |
| Reviewer | `Reviewer · Conventions` (standing), `Reviewer · Agent docs` (fresh) | Reviews diffs, not reports; sends ok or numbered must-fixes at a SHA |

Only `Engineer · Code paths` and the Verifier build, one at a time; the manager grants the slot.

## Steps

| # | Step | Who | State |
|---|---|---|---|
| 1 | The 18 `git mv`s plus relative link-target rewrites, in one commit (the pre-commit hook fails on any broken link); merged into #303 at once | `Engineer · Moves` | not started |
| 2a | `AGENTS.md`, `CLAUDE.md`, `CONVENTIONS.md`, `README.md`, `CONTRIBUTING.md`, `Packages/README.md`, `conventions/swift.md`, `testing.md`, the debt issues | `Engineer · Front door` | not started |
| 2b | Everything else under `docs/`: links after the moves, the map, `conventions/docs.md`, the trims, the split, the closed plans, citations | `Engineer · Docs content` | not started |
| 2c | The project, the Gallery's rules engine and parser test, CI, tools, comment paths; the builds | `Engineer · Code paths` | not started |
| 2d | forge: first the Roles table, naming rule and defaults in the session rules, pushed alone; then the shared doc rules to `docs/conventions/docs.md`, D-46, the paths | `Engineer · forge rules` | not started |
| 2f | forge, from `origin/main` alongside 2d: `tools/docs/check.py` learns the layout (twelve checks, driven by a per-repo `docs/layout.toml`), with `unittest` tests; merged into 2d's branch | `Engineer · Docs check` | not started |
| 2e | forge, from 2d's roles commit: role agents, the `start-child` skill and its templates, `child-handback`, the install layer, `claude-config.md`, D-64; merged into 2d's branch | `Engineer · Roles kit` | not started |
| 3 | Merge 2a, 2b, 2c into #303 in that order; trivial conflicts only | manager | not started |
| 4 | Verify; review in parallel: the independent reviewer (#303 and the forge PR), the conventions lead, Alex (the roles kit), the director | Verifier, Reviewers, Alex | not started |
| 5 | Must-fixes to their owners; re-verify; #303 ready at the approved SHA | owners, Verifier, manager | not started |

2a–2c start from step 1's commit, so nobody edits a path that's about to move. 2d and 2f start together from forge's `origin/main`; 2e starts from 2d's roles commit. A step ends with its branch pushed: that's the refresh point. The manager fetches, re-runs the open-branch check, and stops if the base moved under it.

## The target tree

```text
/        README.md AGENTS.md CLAUDE.md CONVENTIONS.md CONTRIBUTING.md LICENSE
docs/
  README.md     the map: what each folder holds and where to start; no rules
  roadmap.md
  conventions/  ui, swiftui, swift, testing, docs
  app/          overview, navigation, system-surfaces, files-and-ar, size, problem-reports
  features/     discover, create, workspace (renamed plate.md in Phase 3), ai
  ui/           gallery, components, help-and-tips, snapshot-tests
  guides/       testflight, printing-on-a-real-printer
  store/        unchanged, plus compliance
  plans/        unchanged, plus five plans moved to done/
  reports/      unchanged, plus 2026-12-13-plate-wgpu-device-gate.md
  mockups/      unchanged inside
```

`App/Resources/Help/` stays as it is: its rewrite is Phase 3's (forge `16-docs-pass`).

## Moves

Counts were taken at `ce71c6d` with the commands under *Commands*. "Code" is lines in Swift, the project, workflows, tools and spec naming the old path; "forge" is lines in forge files that aren't frozen.

| Old | New | Code | forge | Also changes |
|---|---|---|---|---|
| `docs/ui-rules.md` | `docs/conventions/ui.md` | 32 | 10 | the project path (`project.pbxproj` L132); the bundle lookups (`RulesDocument.swift` L33, `AboutSettings.swift` L78); strings (`RulesView.swift` L33, `AboutSettings.swift` L43); `app.yml` L61, L83 |
| `docs/swiftui-conventions.md` | `docs/conventions/swiftui.md` | 10 | 9 | `SourceLintTests`' messages |
| `docs/gallery.md` | `docs/ui/gallery.md` | 23 | 8 | `AboutSettings.swift` L10, a GitHub link (it 404s until `feat/ui-overhaul` reaches `main`), and L60's string |
| `docs/components.md` | `docs/ui/components.md` | 1 | 3 | its help-and-tips section splits to `ui/help-and-tips.md` |
| `docs/snapshot-tests.md` | `docs/ui/snapshot-tests.md` | 16 | 2 | `TestSupport/Snapshot.swift` L8, L16; 12 snapshot suites' comments |
| `docs/ios-app.md` | `docs/app/overview.md` | 1 | 4 | `Config/Base.xcconfig` L8 |
| `docs/app-structure.md` | `docs/app/navigation.md` | 1 | 6 | `App/Sources/RootView.swift` L9; forge `tools/github/backlog.json` L380 |
| `docs/system-surfaces.md` | `docs/app/system-surfaces.md` | 1 | 1 | `spec/print-activity-state.schema.json` L5 |
| `docs/files-and-ar.md` | `docs/app/files-and-ar.md` | 1 | 0 | `SharedImports.swift` L7 |
| `docs/app-size.md` | `docs/app/size.md` | 5 | 2 | `app-size.yml` L3; `size_report.py` L276, L314; `strip-frameworks.sh` L9; `Base.xcconfig` L38 |
| `docs/problem-reports.md` | `docs/app/problem-reports.md` | 2 | 0 | `tools/diagnostics/README.md` |
| `docs/discover.md` | `docs/features/discover.md` | 3 | 0 | three Discover views' comments |
| `docs/create.md` | `docs/features/create.md` | 2 | 0 | content untouched: Phase 3 rewrites it |
| `docs/workspace.md` | `docs/features/workspace.md` | 3 | 2 | no rename: Phase 3 renames it `plate.md` with its rewrite |
| `docs/ai.md` | `docs/features/ai.md` | 1 | 0 | `size_report.py` L195 |
| `docs/printing-on-a-real-printer.md` | `docs/guides/printing-on-a-real-printer.md` | 0 | 0 | — |
| `docs/app-store-compliance.md` | `docs/store/compliance.md` | 0 | 2 | `README.md`, `CONTRIBUTING.md`; forge D-38, roadmap |
| `docs/plate-wgpu-device-gate.md` | `docs/reports/2026-12-13-plate-wgpu-device-gate.md` | 0 | 0 | a waived gate is a record, frozen from now |

**Totals:**
- 103 code lines name a moving doc. 17 of them are comments in `App/` (7 in `App/Sources`, 10 in `App/Tests`). 36 aren't comments: the project, workflows, tool code, lint messages, and the Gallery's strings and link.
- In forge, about 43 lines in 18 live files name a moving doc. The nine frozen files with 54 mentions get link-target fixes only.

**What stays where it is:**
- `docs/guides/testflight.md`: `tools/testflight/preflight.sh` L25 builds a GitHub URL to it.
- `docs/store/*`: the store tools read their files by path.
- `docs/mockups/**`: the mockup tools need the round shape.
- `docs/plans/**` and `docs/reports/**`, apart from the five plans closing and the gate record.

## Sections cut, with the owner kept

| Cut | Owner kept |
|---|---|
| `CLAUDE.md`: everything but the import and the Claude-only notes | the owners under *Rule owners* |
| `app/overview.md`: the package list, the testing section, the "Before Library" history, the revision counter | `Packages/README.md`, `conventions/testing.md`, git |
| `app/navigation.md`: "Where it's going" | the navigation plans, closed with Outcomes |
| `ui/components.md`: text restating the UI rules and the Gallery; the adoption history and to-dos | `conventions/ui.md`, `ui/gallery.md`; open to-dos go to an issue |
| `ui/snapshot-tests.md`: "swift-snapshot-testing, as tried" | `plans/snapshot-testing-library.md` |
| `mockups/README.md`: `_shared/` and `working/`, which don't exist | what exists |
| `conventions/swiftui.md`: wording that restates UI rules | citations (`UI-n`) |
| `tools/diagnostics/README.md`: the repeat of problem reports | `app/problem-reports.md` |
| `Packages/README.md`: `DesignKit` and `HubClient` rows (no folders) | a "Planned" line |
| `README.md`: the tab table that says "Projects", and the license list | "Library"; a link to `Packages/README.md` |

No plan, decision or report is deleted (forge D-46).

## Plans that close

Each moves to `plans/done/` with an Outcome line.

| Plan | Evidence | Outcome |
|---|---|---|
| `create-library-polish.md` | #227 was closed by #228 on 2026-12-14 | Landed in #228 |
| `navigation-rework.md` | #119; built in #152–#162 (five tabs, Library, Search, Create's two goals); round 3 is the reference | Built; what's left is forge's UI overhaul |
| `navigation-build.md` | #119; last commit #226 | Same |
| `navigation-rework-mockups.md` | the brief for rounds 1–3, all reviewed | Finished: round 3 is the reference |
| `mockups-in-repo.md` | #129; importer and renderer built (#120), three rounds imported | Built and used; forge's `12-cleanup` retires the tools and the skill |

These stay active:
- `create-camera.md`: #142 is open, and 27 code comments cite it.
- `gallery-capture.md`: forge's 05 Create continues it.
- `snapshot-testing-library.md`: agreed with Alex, not started.

## Rule owners

Every rule in today's `CLAUDE.md` gets exactly one owner. Every other place that states it links the owner instead.

| Rule | Owner |
|---|---|
| Tabs, iPhone and iPad, system components, kit first | `conventions/ui.md` UI-1–4 (already there) |
| How SwiftUI is written | `conventions/swiftui.md` |
| Concurrency, `@unchecked Sendable`, queues, accessibility ids, how to write a localized string | `conventions/swift.md` |
| Strings in the String Catalog | UI-29. `CONVENTIONS.md` notes the gap: App, Gallery and Extensions have no catalog until forge's `04-words` adds one per area |
| Packages, kinds, licenses, which packages are portable | `Packages/README.md`; the `portable.yml` matrix is the list |
| Tests, snapshots, test plans, previews | `conventions/testing.md` (the rules); `ui/snapshot-tests.md` (how) |
| Architecture, product, printers, AI, files, units | `CONVENTIONS.md`, one line each, linking the feature doc |
| SPDX, licenses, secrets, comments, no Claude attribution | `CONVENTIONS.md` |
| Ask Alex first; releases | `CONVENTIONS.md` |
| Git, issues, PRs, release notes | forge's session rules, D-37, D-57; `CONVENTIONS.md` keeps only forge-ios facts (required checks, `skip-snapshots`, the `Unit` and `Forge` plans) |
| Doc rules | forge `docs/conventions/docs.md` (shared); forge-ios `docs/conventions/docs.md` (folders, naming) |
| Mockups | `docs/mockups/README.md` |
| Commands | `AGENTS.md` (build); `conventions/testing.md` (tests); forge's sandbox rules |
| Definition of done | `CONVENTIONS.md` |

**Sizes:**
- `AGENTS.md` ≤ 80 lines, `CLAUDE.md` ≤ 30 lines (starting with `@AGENTS.md`), and `CONVENTIONS.md` ≤ 150 lines. These three are loaded into every session.
- Each rulebook ≤ 400 lines, because a rulebook is read whole whenever its topic is touched.

## The new Swift and testing rules, from the code

Each rule was checked at `d3a2ff1` (699 Swift files) with three call sites; `Engineer · Front door` cites them in the rulebooks.

| Rule | What the code shows |
|---|---|
| UI models are `@MainActor @Observable final class` | 45 of 45 (`PrinterStore.swift:10`, `LiveCamera.swift:22`, `GalleryRoot.swift:153`) |
| Heavy work leaves the main actor with `Sendable` values, and the result is assigned back on main | 52 `Task.detached` (`ScanModelSession.swift:357`, `CanvasScene.swift:158`, `ARCamera.swift:166`) |
| `MainActor.assumeIsolated` only in callbacks Apple delivers on main | 12, all fit |
| `@unchecked Sendable` names its lock, queue or reason in a comment | 9 of 24 do; the other 15 go in one issue |
| `DispatchQueue` only where an Apple API wants one, or a private serial queue for blocking I/O | 8; one more (`GalleryPerformance.swift:111`, `main.async`) goes to the conventions lead |
| Swift 6, complete checking, `@MainActor` written out | `Config/Base.xcconfig` L24–25; no default isolation anywhere |
| Accessibility ids: dotted kebab-case, never localized | 762 uses; about 50 lowerCamel ones go in one issue |
| Strings: the English text is the key; `String(localized:comment:)` outside views; `bundle: .module` in packages | 717 `String(localized:`, 361 `bundle: .module`; 4 catalogs, all in packages |
| Swift Testing; XCTest only for UI tests | 104 files vs 1 (`App/UITests/StoreScreenshots.swift`) |
| Fakes at seams | `FakeSlicer: PlateSlicing`, `PrinterKitConformance`'s `ReplayServer`, `MockTransport`, `MockHTTPClient` |
| A rule a script can decide becomes a source-lint test, with an allowlist that only shrinks | `SourceLintTests`, `LintAllowlist`; it scans ForgeUI and the Gallery only |
| Views don't use `.shared` | 15 of 24 app view files do; one issue for Phase 1's rebuilds |

## The Gallery's rules engine

The Gallery bundles `docs/ui-rules.md` into the app and builds its Rules tab from it. `RulesDocument` reads `## Topic`, `### N. Title` and the last `**Check:**` line; it treats anything before the first topic as the introduction, except a `**Status:**` line.

When the page moves:
- **The project** points the resource at `docs/conventions/ui.md`.
- **The lookups** change. The bundled file takes the new name, `ui.md`, so both `forResource: "ui-rules"` lookups change with it.
- **The parser** skips a leading `---` frontmatter block, ready for Phase 1.
- **A new parser test** reads both shapes, with and without frontmatter, and checks that the bundled page gives every rule and topic. No test covers the parser today; `RegistryTests` checks only the bundled page.
- **Rule numbers** stay in the headings without a prefix: `### UI-22.` wouldn't parse.

## forge and forge-android

`Engineer · forge rules` makes one forge PR from `origin/main`:
- **The shared doc rules** (today's rules 1–11 in forge `docs/README.md`, the layout table and "checked automatically") move to forge `docs/conventions/docs.md`. forge's `docs/README.md` becomes a map. Every "forge docs rule N" reference follows: `check.py`'s messages, the session rules, D-46, the templates.
- **D-46 gets a dated amendment:**
  - kept-current docs may sit in area folders of three or more docs;
  - the doc rules live in `docs/conventions/docs.md`;
  - `AGENTS.md`, `CONVENTIONS.md` and `docs/conventions/` join the layout table.
- **Every moved forge-ios path** is updated in forge's kept-current docs and active plans. In `16-docs-pass.md`, L76–85 get the new folders, and L81 becomes "`features/workspace.md`: renamed `features/plate.md`". Frozen reports and `plans/done/` get link-target fixes only.
- **Roles first.** Its first commit, pushed alone, puts the Roles table, the role-first naming rule and the per-role defaults (model and effort) into `tools/claude/rules/coordinating-sessions.md`.

`Engineer · Roles kit` builds on that commit, in forge's `tools/claude/`, on files of its own:
- **read-only agents** for reviewer, researcher and verifier, with no `Edit`, `Write` or `NotebookEdit`;
- **a `start-child` skill** that titles a child, fills its role's brief template, saves the brief, sets the model and effort, and starts the session or proposes a card;
- **`child-handback`,** taught what each role hands back;
- **the install layer:** `install.sh`, `--check` and `test.sh` for agents;
- **the docs:** `claude-config.md` and a D-64 update.

Its branch merges into the forge PR's head, and Alex reviews it himself. The settings fragment, permission modes and the check files don't change, and neither do the hooks, except two changes to `session-start.sh`: one word in its message ("coordinator" becomes "director"), and its drift check now also watches `tools/claude/agents/`, so installed agents can't drift unnoticed. The rules also gain one line: every child stays open until the director says it's OK to archive (Alex, 2026-12-16).

`Engineer · Docs check` teaches forge's docs check the layout (Alex: "Do 1-12"):
- **The twelve checks:**
  - no loose docs;
  - known folders only;
  - folder rules;
  - kebab-case names;
  - dated reports;
  - no stutter;
  - `docpath`: backticked and code-comment doc paths must exist;
  - sibling links;
  - the rulebook shape the Gallery's parser reads;
  - a complete `CONVENTIONS.md` index;
  - caps by kind;
  - frozen docs stay frozen.
- **Opt-in:** a repo's `docs/layout.toml` turns the checks on, so repos without one see no change. forge gets its own layout file, and forge-ios's comes in #303 from `Engineer · Docs content`.
- **Structure:** `check.py` becomes the entry point over a `tools/docs/checks/` package, with `unittest` tests.
- **The repo check:** running the tests there needs a line in the protected `scripts/check.repo.sh`, which Alex approves. Until then they run in a small Linux workflow.

**Making it transferable** (Alex, 2026-12-16: "Ensure the patterns we establish are easily transferable to the other forge repos"): #180 also adds templates in forge's `docs/templates/` for `AGENTS.md`, `CLAUDE.md`, `CONVENTIONS.md`, a rulebook, `docs/layout.toml` and `docs/README.md` as a map, plus a guide, `docs/guides/adopting-the-docs-layout.md`, with the steps and the check that proves each. Two more approved changes ride along: `scripts/check.repo.sh` runs the docs-check tests, and forge's `CLAUDE.md` points at `docs/conventions/docs.md`. The other repos aren't edited in this effort; each adopts the pattern later, in its own session and PR, following the guide.

forge-android's one-line fix (`docs/app-structure.md` L3) is the director's.

## Verification

The Verifier runs every check on the combined branch and reports each with its command and result. Engineers run the ones that touch their files before they report.

1. **Docs:**
   - `python3 ~/Development/forge/tools/docs/check.py . --strict` is clean in forge-ios, and in forge on its branch.
   - The full `scripts/check.sh` passes in both.
2. **The new docs check:**
   - Clean on forge-ios with its `layout.toml`.
   - `unittest` passes.
   - **No regression:** forge-android, SlicerKit, ViewportKit and forge-business, which have no layout file, give the same output as `origin/main`'s check.

   **No old path is left.** A throwaway script greps every old path from the move table across forge-ios, forge, forge-android, SlicerKit, ViewportKit and forge-business. Every hit is explained; only frozen prose that isn't a link may remain.
3. **The app:**
   - `Forge` and `Gallery` build for the simulator.
   - `Unit` passes, including `RegistryTests`, `SourceLintTests` and the new parser test.
   - The Rules tab lists all 53 rules, with no frontmatter in its introduction.
   - No snapshot reference changes.
4. **CI:**
   - `actionlint` passes on the changed workflows.
   - Every `app.yml` path filter names files that exist (`git ls-files`).
   - The app-size workflow's doc path exists.
5. **Claude rules and the roles kit:**
   - `./tools/claude/test.sh` passes in forge, with its new agents case.
   - Every agent parses, with no edit tools and a valid model.
   - `start-child`'s dry run is right for every role.
   - `install.sh --check` matches after Alex installs.
6. **The front door:**
   - `@AGENTS.md` sits on its own line outside any code block (the static check). The live `/context` check is the director's, in the first session Alex starts after the merge.
   - The sizes hold.
   - No rule's text appears in two places.
7. **Tidiness:** each touched doc's headings, status line and links are consistent. The independent reviewer judges this too.

## Commands

Run from the worktree root. From a worktree, `../forge` doesn't resolve, so use `~/Development/forge`.

```bash
git grep -n -o -E 'docs/[A-Za-z0-9/_.-]*\.md' -- '*.swift' '*.pbxproj' '*.xcconfig' '.github/**' 'tools/**' 'spec/**'
git -C ~/Development/forge grep -n -E 'docs/(ui-rules|swiftui-conventions|gallery|components|snapshot-tests|ios-app|app-structure|system-surfaces|workspace|app-size|app-store-compliance)\.md' origin/main
python3 ~/Development/forge/tools/docs/check.py . --strict
git diff -U0 -- '*.swift' | rg '^[+-][^+-]' | rg -v '^[+-]\s*(//|///|\*)'    # comment-only proof: prints nothing
```

## How we'll know it's done

- [ ] Every check under *Verification* passes, with its output in the PR.
- [ ] `Reviewer · Agent docs`, `Reviewer · Conventions` and the director approved #303 at one SHA; Alex approved the roles kit.
- [ ] forge's PR merged, Alex installed it, #303 merged, and forge-android's fix is in.
- [ ] The debt issues are open: `@unchecked Sendable` comments, `.shared` in views, the Gallery's lowerCamel ids.
- [ ] After #180 and #303 merge, the director opens one rollout issue per repo (forge-android, SlicerKit, ViewportKit, forge-business) with the adoption guide's checklist. Each repo adopts in its own session and PR, when Alex starts it.
- [ ] Follow-ups opened: #309 (the Rules parser drops a rule above the first topic, found in review, predates this PR); #310 (convert `swiftui.md` to numbered `SWIFTUI-n` rules, the conventions lead's call).
- [ ] #297 closes with its outcome.
