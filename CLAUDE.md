# CLAUDE.md

@AGENTS.md

## Claude Code only
- **The rules are in [`CONVENTIONS.md`](CONVENTIONS.md);** read it, and the rulebook it names, before changing what it covers.
- **Start with `/kickoff`** from forge (`../forge/.claude/skills/kickoff/SKILL.md`): read the docs, check them against this machine, and write your reading, plan and doubts in plan mode before changing anything. The order of work across repos: forge `docs/guides/working-with-claude.md`.
- **Session rules come from this repo's `.claude/rules/`,** synced from forge's `tools/claude/rules/` by its `sync-check.sh`: worktrees, branches and pull requests; commands in the sandbox; plan and docs passes; coordinating sessions. Copies installed in `~/.claude/rules/` load too, until they're removed. Track work with the `track-work` skill and forge's `tools/github/track.py`.
- **The rulebooks load as path rules:** each `.claude/rules/<name>.md` links to `docs/conventions/<name>.md`, whose `paths:` decide when it loads.
- **In the sandbox, run `xcodebuild` and `swift` as plain commands:** no `cd` before them and no redirect after them, so they run outside Claude's sandbox, where SwiftPM's and the macros' own sandboxes work. Point them at paths (`-project <path>/Forge.xcodeproj`, `--package-path <path>`), and cut output with `-quiet` or `-resultBundlePath`. Run them from your own worktree.
- **The Gallery's shaders need Apple's Metal toolchain,** once per Mac: [`docs/ui/gallery.md`](docs/ui/gallery.md), *Running it*.
- **Look at the app** through the snapshot pictures; the iOS Simulator tools only when the task asks for them.
- **Skills:** `track-work` (forge) and `mockups` (`.claude/skills/mockups`).
