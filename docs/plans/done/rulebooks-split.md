# Plan: short rulebooks that load what a task needs ([h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439))

**Status:** done (2026-12-24; Alex agreed the spec and its four decisions the same day) · **Updated:** 2026-12-24

**Outcome:** landed in [h3ckman/forge-ios#455](https://github.com/h3ckman/forge-ios/pull/455): a view file loads 61,341 bytes of rules instead of 98,798, a test 11,768 instead of 18,186, and the repo check's `rule-paths` step keeps the patterns right. Step 7, the Gallery's Rules tab, is its own issue, [h3ckman/forge-ios#457](https://github.com/h3ckman/forge-ios/issues/457).

**Goal:** a session that opens a Swift file loads the rules for it in a few thousand tokens, not twenty-five thousand, with every numbered rule still in exactly one place; and `CLAUDE.md` becomes the one line `@AGENTS.md` ([h3ckman/forge#386](https://github.com/h3ckman/forge/issues/386)). From the prompt audit, proposal 5 ([h3ckman/forge#354](https://github.com/h3ckman/forge/issues/354)); Alex approved the split on 2026-12-23.

## What loads today
Claude Code loads a `.claude/rules/` file with a `paths:` list "when Claude uses the Read, Write, or Edit tool on a matching file", or reads one with `cat` or `head`, and "removes the frontmatter before loading the rule into context" ([How Claude remembers your project](https://code.claude.com/docs/en/memory), "Path-specific rules", read 2026-12-24). Each of forge-ios's eleven rulebooks is such a rule, through a link in `.claude/rules/`.

`tools/rules/loaded.py <file>` (new, in this PR) reads each rule's patterns as that guide writes them (`**` crosses folders, `*` doesn't, `{a,b}` expands) and adds up the bytes, frontmatter left out, at `origin/main` `0975c88d`:

| Opening | Rules loaded | Bytes |
|---|---|---|
| a view, `App/Sources/Discover/Home/DiscoverHomeView.swift` | swift, the four SwiftUI books, the four UI books, engineering | 98,798 |
| a model, `App/Sources/Discover/DiscoverModel.swift` | the same ten | 98,798 |
| a test, `App/Tests/DiscoverTests.swift` | swift, testing, engineering | 18,186 |
| the view and its test, one session | eleven | 106,744 |

`engineering.md` (2,947 bytes) is the kit's and stays as it is; the other bytes are this repo's. The view and the model load the same rules because every pattern is by folder.

## The short rule
Each rulebook keeps its file, its title, its topics and every `### N. Title` heading as written, so links to a rule (`swiftui.md#5-one-source-of-truth-per-value`), the Gallery's Rules tab (`RulesDocument`) and its tests (`RulesDocumentTests`, `RegistryTests`) keep working. Under each heading go one line, the rule itself, and its `**Check:**` line, within forge DOC-13's three lines. Everything else moves to the book's reference doc: examples, reasons (`**Why:**`), exceptions, Apple's links and the history behind a choice. The line ends with a link to the rule's entry there.

UI-5 today is a heading, a 324-byte paragraph and a Check line; after:

```markdown
### 5. Tabs only navigate
A tab never runs an action, never hides when empty, and badges only what needs attention. [More](reference/ui-structure.md#ui-5)
**Check:** Review.
```

A book's introduction keeps its citation line ("Cite as UI-n", numbers never change) and says where the reference doc is; anything else in it moves too.

## The reference docs
One per rulebook file, in `docs/conventions/reference/` under the same name (`ui-structure.md` → `reference/ui-structure.md`), so each stays under the docs check's 400-line cap for files in `docs/conventions/`; the spec first said one per family. Each has one `## PREFIX-n` heading per rule that has more to say, with the rule's title linked back to it, the shape the Swift rules' examples already used; `docs/guides/swift-examples.md` moved in as `reference/swift.md`. No `### ` headings, so the docs check never reads one as a second home for a rule. They aren't path rules: a session reads one when a rule's line isn't enough. `docs.md` (one rule) needs none.

## Each rulebook

| Rulebook | Rules | Stays | Moves to its reference doc | Bytes now | Short, estimated |
|---|---|---|---|---|---|
| `ui.md` | index | title, citation line, the parts table | "how strictly to read them" (it's UI-52) | 2,174 | 900 |
| `ui-structure.md` | UI 1–14, 49, 52 | heading, one line, Check | examples, HIG links, the checkpoint history | 12,640 | 3,900 |
| `ui-presentation.md` | UI 15–29, 46, 47, 50, 51, 54 | the same | the same | 12,581 | 3,800 |
| `ui-style.md` | UI 30–45, 48, 53 | the same | the same, and the contrast numbers | 14,717 | 5,100 |
| `swiftui.md` | SWIFTUI 1–17 | the same, and the Spellings table (SWIFTUI-17's check, read by `scripts/check.repo.sh`) | "How to use this page", Apple's references | 16,594 | 4,500 |
| `swiftui-layout.md` | SWIFTUI 18–39 | heading, one line, Check | Apple's links, examples | 9,197 | 4,600 |
| `swiftui-navigation.md` | SWIFTUI 40–62 | the same | the same | 11,335 | 4,500 |
| `swiftui-style.md` | SWIFTUI 63–87 | the same | the same | 11,036 | 5,400 |
| `swift.md` | SWIFT 1–10 | the same | the "Examples:" lines and reasons | 7,325 | 3,800 |
| `testing.md` | TEST 1–8 | the same | reasons; *Commands* becomes the `run-tests` skill | 8,040 | 2,400 |
| `docs.md` | DOC 1 | as it is | nothing | 1,805 | 1,800 |

The estimates count each heading, the first sentence of each rule and each Check line as they are today, plus 700 bytes a book for its title and introduction. The Spellings table stays because a rule's check reads it; if it pushes `swiftui.md` past the estimate, it stays anyway.

## The patterns
The issue asks for narrower patterns by file type where it's clear. For views it isn't: of the 773 Swift files under the UI folders today, 501 declare a view, a view modifier, a style, a shape, a layout or a preview, and 248 of those have names that no pattern by name catches (`ForgeUI/Patterns/Collections/GlassCard.swift`, the Gallery's `Entries/**`, `Settings/SettingsHelpSection.swift`). Patterns like `**/*View.swift` would leave half the views without their rules. So:

| Rulebook | `paths:` today | After |
|---|---|---|
| the four UI books | `App/Sources/**`, `Gallery/Sources/**`, `Extensions/**` and four package folders, every file type | the same folders, Swift files only, plus the String Catalogs (UI-29 is about their words): `Extensions/` and the four packages' `*.xcstrings`, and `App/Resources/Strings/*.xcstrings`, where the app's catalogs live. Assets and plists load nothing |
| the four SwiftUI books | `{App,Gallery}/Sources/**/*.swift`, `Extensions/**/*.swift`, four packages | unchanged |
| `swift.md` | `**/*.swift` | unchanged |
| `testing.md` | `**/Tests/**`, `App/UITests/**`, `TestSupport/**`, `*.xctestplan` | unchanged |
| `docs.md` | `**/*.md` | unchanged |

**How a view that doesn't match still gets its rules:** the patterns stay by folder, so every view in a UI folder matches by where it is, whatever its name. The one way to miss is a view in a folder the patterns don't name, such as a new package with views. `tools/rules/loaded.py --check` catches that: it lists every tracked Swift file that declares a `View`, `ViewModifier`, style, `Shape`, `Layout` or `#Preview`, and fails, naming the file, when one doesn't load the UI and SwiftUI books; and it fails when a test file doesn't load `testing.md`. It has its own tests (a view in a new folder fails, a model loads no testing rules).

A model file in a UI folder still loads the UI and SwiftUI books, but short ones: about 39 KB instead of 99 KB.

## The skills
How-tos load only when used, as skills in `.claude/skills/<name>/SKILL.md` ("Description in context, full skill loads when invoked", [Extend Claude with skills](https://code.claude.com/docs/en/skills)). The steps move into the skill, and the doc they came from keeps a one-line pointer, so each fact has one home.

| Skill | From | Steps |
|---|---|---|
| `run-tests` | `testing.md` *Commands* | the app's tests, the `Unit` plan, one package, a portable package on Linux, the audit, the Mac checks before "ready" and the dispatch |
| `snapshots` | `docs/ui/snapshot-tests.md`, *Adding a screen* and *Reading and accepting a failure*; TEST-7 | add a screen's snapshots, record references on the one device, read and accept a failure |
| `gallery-entry` | `docs/ui/gallery.md`, *Adding an entry* | a kit piece's entry: sample data, variants, states, the rules it cites, its snapshots |

Each description costs about 250 bytes in every session, 750 bytes for the three.

## After

| Opening | Before | Estimated | Measured |
|---|---|---|---|
| the view | 98,798 | about 39,000 | 61,341 |
| the model | 98,798 | about 39,000 | 61,341 |
| the test | 18,186 | about 9,100 | 11,768 |
| the view and its test | 106,744 | about 41,800 | 64,879 |

Measured with `tools/rules/loaded.py` after the split. The rules' own lines came in near the estimate; the estimate left out each rule's `[More]` link (5,655 bytes across the UI and SwiftUI books) and allowed 700 bytes a book for the introductions, topic pointers and the Spellings table, which take 13,364. Going further means fewer books to load (merging a family's books) or a model not loading the view books, which needs patterns this spec rejected.

## `CLAUDE.md`
After the split, as forge-ios's rows in section 6 of forge's [`docs/plans/agents-layout.md`](https://github.com/h3ckman/forge/blob/main/docs/plans/agents-layout.md) say: `CLAUDE.md`'s lines move into `AGENTS.md`, rewritten per row (the `CONVENTIONS.md` line dropped, the kickoff and session-rules lines in the template's wording, "the iOS Simulator tools" becomes "a simulator", the skills line naming the kit's and this repo's `mockups`, `run-tests`, `snapshots` and `gallery-entry`), and `CLAUDE.md` becomes `@AGENTS.md`. `AGENTS.md` stays under its 80 lines. forge-android's move is the example ([h3ckman/forge-android#33](https://github.com/h3ckman/forge-android/pull/33)).

## Steps, in order
| # | Step | Issue | State |
|---|---|---|---|
| 1 | This spec and `tools/rules/loaded.py`, as a draft PR; Alex agrees it | forge-ios#439 | done |
| 2 | `loaded.py --check` and its tests, committed failing first; the check in `scripts/check.repo.sh` | forge-ios#439 | done |
| 3 | The split, one family at a time: the reference docs, the short rules, the UI books' patterns, the links into them | forge-ios#439 | done |
| 4 | The three skills, and their docs' pointers | forge-ios#439 | done |
| 5 | `CLAUDE.md` into `AGENTS.md` | forge#386 | done |
| 6 | The checks and the after-bytes in the PR body | forge-ios#439 | done |
| 7 | The Gallery's Rules tab shows each rule's reference entry | [forge-ios#457](https://github.com/h3ckman/forge-ios/issues/457) | not started |

## How we'll know it's done
- `python3 tools/rules/loaded.py --check` passes, and its tests pass (`python3 -m unittest discover -s tools/rules`).
- `python3 tools/rules/loaded.py <the three files>` prints the after-bytes, in the PR beside the before.
- Every rule number from before is a `### N.` heading exactly once (the docs check's `rule`), and every link resolves: `python3 scripts/docs-check/check.py . --strict`.
- `./scripts/check.sh` passes; the Gallery's `RulesDocumentTests` and `RegistryTests` pass on the Mac (`App / required`).
- A fresh session in the branch's worktree lists `AGENTS.md` through the import in `/memory`, with no warning from `session-start`.

## Non-goals
- **The kit's rules** (`.agents/rules/`, `engineering.md` included): a kit release changes them.
- **Changing what a rule says,** renumbering, merging books or retiring a rule. A line that can't say a rule in one sentence keeps two, inside DOC-13's three.
- **Renaming view files** to fit a pattern by name.
- **The Gallery's parser:** its Rules tab reads the short books as it reads the long ones today.

## Decisions for Alex
Alex, 2026-12-24: yes to each recommendation below; the follow-up for decision 4 is [h3ckman/forge-ios#457](https://github.com/h3ckman/forge-ios/issues/457).

1. **Where the reference docs live.** (a) `docs/conventions/reference/<family>.md`, beside the rules they explain; `docs.md`'s folder table gains a line. (b) `docs/guides/<family>-examples.md`, as `swift-examples.md` is today; guides are otherwise how-tos for a person at a device. Recommendation: (a), moving `swift-examples.md` in. If not answered: (a).
2. **Apple's links.** (a) They move to the reference doc with the examples: the short books stay near the estimates. (b) The short rule keeps its one Apple link: about 8 KB more for a view file. Recommendation: (a); `ui.md`'s and `swiftui.md`'s introductions then say the reference doc holds each rule's Apple source. If not answered: (a).
3. **Where `loaded.py --check` runs.** (a) In `scripts/check.repo.sh`'s `rules` check, so every commit and the pre-commit hook run it; that file is protected, so it needs your yes. (b) Only by hand and in the PR body. Recommendation: (a). If not answered: (b), and an issue for (a).
4. **The Gallery's Rules tab shows the short text** (one line and the check per rule) instead of today's paragraph: a change to what people see. (a) Accept it. (b) A follow-up issue to show each rule's reference entry under it. Recommendation: (a), with (b) as an issue. If not answered: (a).
