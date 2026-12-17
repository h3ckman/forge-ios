# Plan: repo-first Claude Code config for every Forge repo ([h3ckman/forge-ios#297](https://github.com/h3ckman/forge-ios/issues/297), part 2)

**Status:** superseded (2026-12-17) · **Updated:** 2026-12-17

**Outcome:** done through forge's own plan, forge `docs/plans/claude-config.md` ([h3ckman/forge#128](https://github.com/h3ckman/forge/issues/128)), not here: the rules, skills, agents and hooks are copies of forge's `tools/claude/`, kept in step by its `sync-check.sh` ([#313](https://github.com/h3ckman/forge-ios/pull/313), [#315](https://github.com/h3ckman/forge-ios/pull/315), [#317](https://github.com/h3ckman/forge-ios/pull/317), [#318](https://github.com/h3ckman/forge-ios/pull/318), [#321](https://github.com/h3ckman/forge-ios/pull/321)). Nothing is left in this repo; removing the copies in `~/.claude/` is Alex's step.

**Goal:** a fresh clone of any Forge repo brings working rules, skills, agents, hooks and plugin choices from the repo itself, laid out the way Claude Code's docs recommend. Each session loads only what it needs. `~/.claude/` keeps Alex's personal preferences only. This follows `agent-docs.md` in this folder (on `feat/ui-overhaul`), which built the rulebooks these rules load.

## Why
- Today every session loads about 102 KB of instructions: the four session rules from `~/.claude/rules/` and the `CLAUDE.md` or `AGENTS.md` of every sibling repo. Plugin and MCP tool definitions added another 131,000 tokens in the director's session before Alex switched plugins off.
- The rulebooks in `docs/conventions/` load only when a session decides to open them.
- A clone on another Mac, or a cleared `~/.claude`, has no rules, hooks or skills, because they're installed from forge's `tools/claude/`.

## Decided

Alex, 2026-12-16:
1. **A fresh clone works from the repo itself.** `~/.claude/rules/` keeps only personal preferences.
2. **Path rules load their whole rulebook, from one source,** as long as that works (Alex). Step 0 showed an `@import` doesn't: inside a rule it resolves from the rule file, and a resolvable import loads at session start whatever `paths:` says (result on #297). So each `.claude/rules/<x>.md` is a symlink to `docs/conventions/<x>.md`, and the rulebook starts with the `paths:` frontmatter (the Gallery's parser already skips frontmatter). Step 2b first confirms a symlinked rule loads only on a matching read. If it doesn't, the rule holds the rulebook's rules by ID and title plus a link, and the docs check verifies the IDs.
3. **forge keeps a `.claude/skills/`** that points at `tools/claude/skills/`, so forge sessions see the kit's skills directly.
4. **Plugins stay on overall, with many switched off,** per repo in committed `.claude/settings.json`. superpowers, xcode, azure, github and figma are off in Alex's user settings. Context7 works.
5. **Skills only, no commands.** No `.mcp.json` in any repo.
5a. **forge's `CLAUDE.md` imports its doc rules and map** (Alex, 2026-12-16: "Do it"), outside backticks so they load. In step 4:
   - L23: "Read first: @docs/README.md (the doc map) and @docs/conventions/docs.md (the doc rules), both loaded with this file; then `docs/overview.md` → `docs/decisions/README.md` → `docs/roadmap.md` → `docs/guides/working-with-claude.md`."
   - L26: "Layout and rules: in the two docs imported above, so this file doesn't repeat them. Every repo uses the same layout, checked in CI by `tools/docs/check.py` (D-46)." The "In short" summary goes.
   - L34: "(docs rule 11)" becomes "(DOC-11)".

   About 13 KB more in every forge session, Alex's choice.
5b. **No spaces in tracked paths.** None today in any Forge repo (checked 2026-12-16). forge's docs check warns on any tracked file or folder whose path has a space, and on an `@` import with an unescaped space or in quotes, so every repo learns it as it adopts the check.

Director, 2026-12-16, under the docs and these decisions:
6. **Where each change lands.**
   - Settings, plugin choices, `.worktreeinclude` and `.gitignore` go to `main`: desktop worktree sessions read settings, hooks, skills and agents from the main checkout ([worktrees](https://code.claude.com/docs/en/worktrees#what-worktrees-share-with-the-main-checkout)).
   - Path rules travel with the rulebooks they import, so in forge-ios they go to `feat/ui-overhaul`. `CLAUDE.md` and `.claude/rules/` load from the worktree.
   - After each config PR merges, `main` merges into `feat/ui-overhaul`.
7. **Alex writes every `.claude/settings*.json`.** They're denied to every session; engineers draft them in the PR body.
8. **No double runs and no gaps.** Until step 6, repo settings carry no `hooks` block, so each hook runs once, from Alex's user install. Step 6 swaps them in one change.
9. **Patterns borrowed now,** rewritten in our words and folded into `start-child` and `child-handback`:
   - the report's status: `DONE`, `DONE_WITH_CONCERNS`, `BLOCKED` or `NEEDS_CONTEXT`, in a message under 15 lines that links the full report;
   - `Ruling: what — why — cost if wrong` lines on the issue, listed again in the final report;
   - at most 3 fix rounds to one child, then the parent rules or escalates;
   - the verifier's evidence gate: a fresh run at the SHA, in this turn, or it doesn't count;
   - a builder check: a subagent reads each brief as the child, unable to ask, before the child starts.

   Later, in their own issue: a debugging skill and the reviewer's confidence score.
10. **Two fixes ride along:** session-start clears `xcrun`'s cache before `xcrun metal -v` (today's false alarm), and `kickoff` moves finished plans to `docs/plans/done/` instead of deleting them.

**Defaults, taken unless Alex says otherwise:**

| Topic | Default |
|---|---|
| Shared rules | A synced copy in each repo, kept in step by forge's `sync-check.sh`, like `check.sh` |
| The kit as a plugin | Later, its own issue. Repo copies meet the clone goal without it |

## PR order

| # | PR | Repo → target | What | After |
|---|---|---|---|---|
| 0 | none | none | **The import test.** Done 2026-12-16: an import inside a `paths:` rule doesn't stay on demand (decision 2; result on #297) | — |
| 1 | [h3ckman/forge#180](https://github.com/h3ckman/forge/pull/180) | forge → `main` | Finished as planned, plus decision 9 in `start-child` and `child-handback`, both fixes in decision 10, forge's `.claude/skills/` pointing at `tools/claude/skills/`, and `coordinating-sessions.md` split: about 2 KB for everyone, the director's and manager's procedures moved into the two skills | 0 |
| 2 | [h3ckman/forge-ios#303](https://github.com/h3ckman/forge-ios/pull/303) | forge-ios → `feat/ui-overhaul` | Merges as approved at `7cb350a`, unchanged | 1 |
| 2b | path rules | forge-ios → `feat/ui-overhaul` | `.claude/rules/{ui,swiftui,swift,testing,docs}.md` as symlinks to the rulebooks, each rulebook gaining its `paths:` frontmatter, after the symlink check in decision 2 (summaries if it fails); every rulebook stays under 40,000 characters, so a 200K-window session gets it whole; `CLAUDE.md` imports `CONVENTIONS.md`; its line saying session rules are installed in `~/.claude/rules/` is corrected; this plan | 0, 2 |
| 3 | config | forge-ios → `main` | Synced copies of the shared rules (`.claude/rules/`), the kit's skills (`.claude/skills/`: track-work, start-child, child-handback), the role agents (`.claude/agents/`) and the hook scripts (`.claude/hooks/`); `.worktreeinclude` (`Config/Signing.local.xcconfig`, `*.local.*`, `.env*`); `.claude/worktrees/` in `.gitignore`; the drafted `.claude/settings.json`. Then `main` merges into `feat/ui-overhaul` | 1 |
| 4 | config | forge → `main` | The same, with `tools/claude/` as the source of the copies; `sync-check.sh` learns the new files; `CLAUDE.md`'s imports (decision 5a); the docs check's space warning (5b); the template's HTML comment wraps `@AGENTS.md` in backticks and drops "installed today" | 1 |
| 5 | rollout | SlicerKit, ViewportKit, forge-android, forge-business → `main`, one PR each | The same pattern; SlicerKit's stale `kickoff` fixed; ViewportKit's `CLAUDE.md` gets a real `@AGENTS.md` import | 3, 4 |
| 6 | switch-over | none: Alex | In one step: add the `hooks` block to each repo's `.claude/settings.json` (commands under `$CLAUDE_PROJECT_DIR/.claude/hooks/`), then remove the user-level hooks, rules and skills and the settings fragment's hooks | 5 merged, every live branch carries the copies |

forge-ios's `mockups` skill is out of date. forge's `12-cleanup` retires it; it isn't fixed here.

## Settings each repo gets

Drafted by an engineer in the PR body, written by Alex:
- `enabledPlugins`: forge-ios `swift-lsp` (and `xcode` if Alex wants it there); SlicerKit and ViewportKit `rust-analyzer-lsp`; forge `pyright-lsp`. Every other plugin stays as Alex's user settings have it.
- `permissions`: ask on the Xcode MCP's write and build tools where `xcode` is on (they act on the workspace open in Xcode, not the session's worktree; `XcodeRM` deletes by default); deny the GitHub MCP's tools (they would bypass guard-bash).
- `claudeMdExcludes` lives in Alex's user settings: the OrcaSlicer and ui-kit-toolkit instruction files.

## The team

Every session runs at Medium effort in its own worktree, and its brief opens with **Your role**. At most 4 children at once; no builds are needed.

| Child | Folders | Steps |
|---|---|---|
| The manager, or `Researcher · Import test` | a scratch repo in `$TMPDIR` | 0 |
| `Engineer · forge rules` (#180's) | forge `tools/claude/`, `.claude/skills/`, `docs/` as #180 has it | 1 |
| `Engineer · Front door` (#303's) | forge-ios `.claude/rules/`, `CLAUDE.md`, this plan | 2b |
| `Engineer · Repo config` | forge-ios and forge root config: `.claude/{rules,skills,agents,hooks}/`, `.worktreeinclude`, `.gitignore`, forge `sync-check.sh` | 3, 4 |
| `Engineer · Rollout` | the root config of SlicerKit, ViewportKit, forge-android and forge-business | 5 |
| `Verifier · Agent docs` | none | the checks below, on each PR |
| `Reviewer · Agent docs` | none | every PR, against Claude Code's documented conventions as well as ours |
| `Reviewer · Conventions` | none | every PR (1–5), against Claude Code's conventions and ours; a PR merges only on both reviewers' oks at the same SHA |

Edits the sandbox refuses under `.claude/skills/` or `.claude/hooks/` are batched into one approval per PR.

## Checks
1. **Step 0's result is on #297,** and 2b's symlink check is recorded there before its rules are written.
2. **A fresh clone works.** Clone each repo into `$TMPDIR`, start `claude` there with only the project's settings, and confirm with `/context` that its rules, skills, agents and settings load. `/doctor prompt-audit` reports no stale or conflicting instructions.
3. **Nothing runs twice or goes missing,** before and after step 6.
4. **forge-ios loads at most 25 KB of instructions at start,** against about 102 KB today. The director re-measures tool-definition tokens with `get_usage`.
5. **Imports follow the [memory docs' path rules](https://code.claude.com/docs/en/memory#import-additional-files):** an `@path` resolves from the file that holds it; a space in a path is escaped with a backslash; a path in quotes or inside a code span or fenced block isn't imported (so `` `@x.md` `` only mentions a file); forward slashes only. Each import appears on `/context` or in the session's instructions, and a mention meant as an import isn't in backticks.
6. **Every repo passes `scripts/check.sh`, forge's docs check and `./tools/claude/test.sh`,** and `sync-check.sh` reports no drift.

## References
- **Claude Code docs** (fetch as Markdown by adding `.md`):
  - [The `.claude` directory](https://code.claude.com/docs/en/claude-directory): what each file does, where it lives, when it loads; the map for this plan.
  - [Memory and rules](https://code.claude.com/docs/en/memory): `CLAUDE.md`, imports, `.claude/rules/` with `paths:`, `claudeMdExcludes`, AGENTS.md, the size limits.
  - [Best practices](https://code.claude.com/docs/en/best-practices), [Skills](https://code.claude.com/docs/en/skills), [Subagents](https://code.claude.com/docs/en/sub-agents), [Settings](https://code.claude.com/docs/en/settings), [Worktrees](https://code.claude.com/docs/en/worktrees), [Plugins: loading](https://code.claude.com/docs/en/plugins/loading), [Output styles](https://code.claude.com/docs/en/output-styles), [Sessions](https://code.claude.com/docs/en/sessions), [Common workflows](https://code.claude.com/docs/en/common-workflows).
- **The research,** local and never committed: `~/Development/claude-code-reference-setup/`, with `README.md` (the reference setup), `research.md` (each fact with its docs anchor), `comparison.md` (ours against it) and the survey of installed plugin skills in its researcher's transcript.
