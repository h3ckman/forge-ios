---
paths:
  - "**/Tests/**"
  - "App/UITests/**"
  - "TestSupport/**"
  - "*.xctestplan"
---

# How we test

**Status:** Current · **Updated:** 2026-12-23 · [h3ckman/forge-ios#297](https://github.com/h3ckman/forge-ios/issues/297), [h3ckman/forge-ios#428](https://github.com/h3ckman/forge-ios/issues/428), [h3ckman/forge-ios#432](https://github.com/h3ckman/forge-ios/issues/432)

The rules for tests in forge-ios: which framework, what a test fakes, snapshots and test plans, lint tests, previews, and the commands that run them. How a snapshot is drawn and which sizes a screen records is [`ui/snapshot-tests.md`](../ui/snapshot-tests.md); the Gallery's matrix is [`ui/gallery.md`](../ui/gallery.md). Cite these rules as `TEST-n`. Numbers never change: a retired rule keeps its number and says so, and a new rule takes the next number. Each rule ends with the check that covers it; "Review" means a person looks in the PR.

## Frameworks and fakes

### 1. Swift Testing; XCTest only for UI tests
Unit, snapshot and package tests use Swift Testing (`@Suite`, `@Test`, `#expect`). XCTest is only for UI tests that drive the app with `XCUIApplication`.
Examples: `Gallery/Tests/RegistryTests.swift:8`, `Packages/PrinterKit/Tests/PrinterKitTests/ConformanceTests.swift:18`; the XCTest files are `App/UITests/StoreScreenshots.swift`, `App/UITests/PlateKeyboardUITests.swift` (the plate's keys on an iPad simulator) and `App/UITests/AccessibilityAuditUITests.swift` (the accessibility audit, run by the `Audit` plan), all in the `ForgeUITests` target, which the `Screenshots` scheme runs.
**Check:** `git grep -l 'import XCTest' -- '*.swift'` lists only `App/UITests/`.

### 2. Fake at the seam, not below it
A test replaces the smallest protocol the code under test talks to, and nothing deeper. The app's slicing tests fake `PlateSlicing` (`FakeSlicer`), never the engine; printer tests use a mock `Transport` or `HTTPClient`.
Examples: `App/Tests/SlicingTests.swift:217` (`FakeSlicer: PlateSlicing`), `Packages/PrinterKit/Tests/PrinterKitTests/Support/Mocks.swift:87` (`MockTransport`) and `:141` (`MockHTTPClient`).
**Check:** Review.

### 3. Slicing correctness is SlicerKit's
The app doesn't test what the engine produces: SlicerKit and its conformance kit do. The app tests its own flow with a fake (`TEST-2`) and runs one smoke test with the real engine, `App/Tests/EngineSmokeTests.swift`.
**Check:** Review.

### 4. Every printer connector passes `PrinterKitConformance`
A connector replays its recorded sessions (plain JSON) through `PrinterKitConformance`'s `ReplayServer` and passes the shared suite, plus its own tests through the mocks. `pk-probe` checks a real printer, read-only. How to add one: [`Packages/PrinterKit/README.md`](../../Packages/PrinterKit/README.md).
**Check:** `swift test --package-path Packages/PrinterKit`.

## Snapshots and test plans

### 5. A screen is snapshot-tested where it branches
Snapshot the layout classes a screen branches at, as [`ui/snapshot-tests.md`](../ui/snapshot-tests.md) says.
Its previews: [SWIFTUI-3](swiftui.md#3-every-app-view-has-previews).
**Check:** Review; the snapshot suites.

### 6. A snapshot suite is skipped in the `Unit` plan
A new snapshot suite goes in `Unit.xctestplan`'s `skippedTests`, as a whole suite: Xcode ignores single Swift Testing functions there. The `Forge` plan runs everything; `Unit` runs everything but the snapshots.
**Why:** CI runs `Unit` on a pull request that touches no UI path.
**Check:** Review of `Unit.xctestplan`.

### 7. References are recorded on one device
Snapshot references are recorded on the iPhone 18 Pro Max simulator, arm64. Other devices fail them. A change records and confirms only the snapshots it touches; CI runs the whole matrix.
**Check:** the snapshot suites.

## Lint tests

### 8. A rule a script can decide becomes a source-lint test
When a rule can be checked by reading source, it becomes a test in `Gallery/Tests/SourceLintTests.swift`, with any exception in `LintAllowlist.swift`, each with its reason. The allowlist only shrinks. The lint scans `Packages/ForgeUI/Sources` and `Gallery/Sources`. The app's glossary lint, `App/Tests/GlossaryLintTests.swift`, checks every screen's text (`App/Sources` and `Extensions/`) for the glossary's banned words, with its allowlist and reasons in the test.
**Why:** a test fails the `Unit` plan every session and CI runs; a rule on a page doesn't.
**Check:** `SourceLintTests` and `GlossaryLintTests`; Review of any line added to `LintAllowlist.swift` or the glossary lint's allowlist.

## Commands

Run them as plain commands in Claude Code's sandbox: no `cd` before, no redirect after ([`CLAUDE.md`](../../CLAUDE.md)). A full run takes a while; run it in the background.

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

One portable package on Linux, in the image CI's `portable` job uses (the one [`.devcontainer/devcontainer.json`](../../.devcontainer/devcontainer.json) names; Docker on a Mac runs it as arm64, CI as amd64). The scratch path keeps the build inside the container:

```bash
docker run --rm -v "$PWD":/work -w /work swift:6.4.4-noble@sha256:bebbd782deedca01bba833c13bc9c59fdedfe021d6ef297d257e2ea316998a64 swift test --package-path Packages/<Name> --scratch-path /tmp/build
```

The same file opens the repo in a dev container or a GitHub Codespace on that image.

The accessibility audit, with contrast, over the app's rebuilt screens in Light, Dark and Light with Increase Contrast (the `Audit` plan, never on a pull request; [`plans/ship-checks.md`](../plans/ship-checks.md)). It builds once and runs the plan once per look on the simulator it's given, an iPhone 18 Pro Max on iOS 27.2 of your own (`xcrun simctl create`); in Claude Code it runs with the sandbox off:

```bash
tools/audit/run.sh <simulator udid>
```

Its accepted findings are in `App/UITests/AuditAllowlist.swift`, each named exactly and linked to the issue that tracks its fix; the list only shrinks. In Light, its Dynamic Type and clipped-text audits print their findings (`AUDIT-REPORT` lines) without gating, until [h3ckman/forge-ios#450](https://github.com/h3ckman/forge-ios/issues/450) and [#451](https://github.com/h3ckman/forge-ios/issues/451) make them repeat.

The repo check: `scripts/check.sh` for the branch, `--staged` for what the pre-commit hook runs, `--all` for every file. Turn the hook on once per clone (Claude Code's session start does it for you):

```bash
git config core.hooksPath .githooks
```

`ARCHS=arm64` because SlicerKit's engine has no Intel simulator slice. The Gallery's tests and `GALLERY_SNAPSHOT_ONLY`: [`ui/gallery.md`](../ui/gallery.md).

**The Mac checks before "ready":** pull requests run only Linux checks, and CI runs the Mac tests once, when a pull request into `main` is marked ready (forge D-70). So before you mark one ready, run on the Mac the commands above that the change touches, and list each command, pass or fail, and the Xcode version (`xcodebuild -version`) in the PR body; no logs. When the Mac can't run them (no build slot, under 20 GB free), for a CI or release change, for a pin bump made by hand, and after a push to a ready pull request that changes app paths, run them on CI instead (a Dependabot bump needs no dispatch: it opens ready, so its pull-request run is its Mac run). `App / required` re-runs when they finish:

```bash
gh workflow run apple.yml --repo h3ckman/forge-ios --ref <branch> -f plan=Forge
```

`-f plan=Forge` runs the snapshot suites without the Gallery's matrix, which flakes on CI's runner; leave the plan out (`full`) only to run the matrix too. `-f plan=Unit` skips the snapshots and is enough only when the PR touches no UI path or carries `skip-snapshots` (Alex only): for any other PR, `App / required` doesn't count a `Unit` run. Add `-f size=true` for the App size report. Which CI jobs run when: CONV-24–26 in [`CONVENTIONS.md`](../../CONVENTIONS.md).
