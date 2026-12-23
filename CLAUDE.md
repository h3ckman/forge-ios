# CLAUDE.md

@AGENTS.md

## Claude Code only
- **The rules are in [`CONVENTIONS.md`](CONVENTIONS.md);** read it, and the rulebook it names, before changing what it covers.
- **Start with `/kickoff`** from forge (`../forge/.claude/skills/kickoff/SKILL.md`): read the docs, check them against this machine, and write your reading, plan and doubts in plan mode before changing anything. The order of work across repos: forge `docs/guides/working-with-claude.md`.
- **Session rules are forge's kit:** this repo's `.claude/rules/`, written by a kit release (forge D-66). Track work with the `track-work` skill and forge's `tools/github/track.py`.
- **The rulebooks load as path rules:** each `.claude/rules/<name>.md` links to `docs/conventions/<name>.md`, whose `paths:` decide when it loads.
- **Builds:** `xcodebuild` and `swift` as plain commands, pointed at paths and run from your own worktree (`sandbox-and-commands.md`), with `-quiet` or `-resultBundlePath`.
- **The Gallery's shaders need Apple's Metal toolchain,** once per Mac: [`docs/ui/gallery.md`](docs/ui/gallery.md), *Running it*.
- **Look at the app** through the snapshot pictures; the iOS Simulator tools only when the task asks for them.
- **Skills:** the kit's (`track-work`, `start-child`, `child-handback`, `merge-slice`, `docs-lookup`, `kit-release`) and this repo's `mockups`.
