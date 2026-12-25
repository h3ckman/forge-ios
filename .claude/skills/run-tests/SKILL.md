---
name: run-tests
description: Run forge-ios's tests and checks - the app's test plans, one package, a portable package on Linux, the accessibility audit, the repo check - and the Mac checks a pull request lists before it's marked ready. Use before saying a change works, and before marking a PR ready.
---
The commands, run as plain commands in Claude Code's sandbox: no `cd` before, no redirect after (`.agents/rules/sandbox-and-commands.md`). A full run takes a while; run it in the background. What to test and how: [`docs/conventions/testing.md`](../../../docs/conventions/testing.md) (TEST-n).

The app's tests, as CI runs them (the `Forge` plan, every test):

```bash
xcodebuild test -project Forge.xcodeproj -scheme Forge -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' ARCHS=arm64
```

Without the snapshot suites (the `Unit` plan):

```bash
xcodebuild test -project Forge.xcodeproj -scheme Forge -testPlan Unit -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' ARCHS=arm64
```

One package (the portable ones also run on Linux in CI):

```bash
swift test --package-path Packages/<Name>
```

One portable package on Linux, in the image CI's `portable` job uses (the one [`.devcontainer/devcontainer.json`](../../../.devcontainer/devcontainer.json) names; Docker on a Mac runs it as arm64, CI as amd64). The scratch path keeps the build inside the container:

```bash
docker run --rm -v "$PWD":/work -w /work swift:6.4.4-noble@sha256:bebbd782deedca01bba833c13bc9c59fdedfe021d6ef297d257e2ea316998a64 swift test --package-path Packages/<Name> --scratch-path /tmp/build
```

The same file opens the repo in a dev container or a GitHub Codespace on that image.

The accessibility audit, with contrast, over the app's rebuilt screens in Light, Dark and Light with Increase Contrast (the `Audit` plan, never on a pull request; [`docs/plans/done/ship-checks.md`](../../../docs/plans/done/ship-checks.md)). It builds once and runs the plan once per look on the simulator it's given, an iPhone 18 Pro Max on iOS 27.2 of your own (`xcrun simctl create`); in Claude Code it runs with the sandbox off:

```bash
tools/audit/run.sh <simulator udid>
```

Its accepted findings are in `App/UITests/AuditAllowlist.swift`, each named exactly and linked to the issue that tracks its fix; the list only shrinks. In Light, its Dynamic Type and clipped-text audits print their findings (`AUDIT-REPORT` lines) without gating, until [h3ckman/forge-ios#450](https://github.com/h3ckman/forge-ios/issues/450) and [#451](https://github.com/h3ckman/forge-ios/issues/451) make them repeat.

The repo check: `scripts/check.sh` for the branch, `--staged` for what the pre-commit hook runs, `--all` for every file. Turn the hook on once per clone (Claude Code's session start does it for you):

```bash
git config core.hooksPath .githooks
```

`ARCHS=arm64` because SlicerKit's engine has no Intel simulator slice. The Gallery's tests and `GALLERY_SNAPSHOT_ONLY`: [`docs/ui/gallery.md`](../../../docs/ui/gallery.md).

**The Mac checks before "ready":** CI runs the Mac tests on every push to a pull request into `main`, drafts included, as the required check `App / required`, stopping at the first failure (CONV-24). Before you mark one ready, still run on the Mac the commands above that the change touches, and list each command, pass or fail, and the Xcode version (`xcodebuild -version`) in the PR body; no logs. A branch with no pull request into `main` runs them by dispatch, whose checks don't count toward `App / required`:

```bash
gh workflow run apple.yml --repo h3ckman/forge-ios --ref <branch> -f plan=Forge
```

`-f plan=Forge` runs the snapshot suites without the Gallery's matrix, which flakes on CI's runner; leave the plan out (`full`) only to run the matrix too. `-f plan=Unit` skips the snapshots. Add `-f size=true` for the App size report. Which CI jobs run when: CONV-24–26 in [`CONVENTIONS.md`](../../../CONVENTIONS.md).
