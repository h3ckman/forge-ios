# Agent docs: drafts of the root files ([h3ckman/forge-ios#297](https://github.com/h3ckman/forge-ios/issues/297))

**Status:** draft, part of [`../agent-docs.md`](../agent-docs.md), for Alex's approval · **Updated:** 2026-12-16

Drafts for PR A. They're proposals: wording changes when PR A is written against the newest base, but the shape, size and owners below are what Alex approves. Plain text, not rendered here as links, so the docs check doesn't treat paths that don't exist yet as broken.

## `AGENTS.md` (new, ≤ 80 lines)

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

## `CLAUDE.md` (≤ 30 lines)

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

Every other line of today's `CLAUDE.md` goes to the owner in the plan's rule table. PR A carries `main`'s newer wording of the required-checks line (h3ckman/forge-ios#253), which `feat/phase-0c` doesn't have yet, so the two branches agree when the umbrella branch reaches `main`.

## `CONVENTIONS.md` (new, ≤ 150 lines)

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
