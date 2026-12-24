---
paths:
  - "**/Tests/**"
  - "App/UITests/**"
  - "TestSupport/**"
  - "*.xctestplan"
---

# How we test

**Status:** Current · **Updated:** 2026-12-24 · [h3ckman/forge-ios#297](https://github.com/h3ckman/forge-ios/issues/297), [h3ckman/forge-ios#428](https://github.com/h3ckman/forge-ios/issues/428), [h3ckman/forge-ios#432](https://github.com/h3ckman/forge-ios/issues/432), [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)

The rules for tests in forge-ios: which framework, what a test fakes, snapshots and test plans, lint tests, previews, and the commands that run them. How a snapshot is drawn and which sizes a screen records is [`ui/snapshot-tests.md`](../ui/snapshot-tests.md); the Gallery's matrix is [`ui/gallery.md`](../ui/gallery.md). Cite these rules as `TEST-n`. Numbers never change: a retired rule keeps its number and says so, and a new rule takes the next number. Each rule ends with the check that covers it; "Review" means a person looks in the PR. Each rule's examples, reasons and Apple sources are in [`reference/testing.md`](reference/testing.md), under its number.

## Frameworks and fakes

### 1. Swift Testing; XCTest only for UI tests
Unit, snapshot and package tests use Swift Testing; XCTest is only for UI tests that drive the app with `XCUIApplication`. [More](reference/testing.md#test-1)
**Check:** `git grep -l 'import XCTest' -- '*.swift'` lists only `App/UITests/`.

### 2. Fake at the seam, not below it
A test replaces the smallest protocol the code under test talks to, and nothing deeper. [More](reference/testing.md#test-2)
**Check:** Review.

### 3. Slicing correctness is SlicerKit's
The app doesn't test what the engine produces: it tests its own flow with a fake (`TEST-2`) and runs one smoke test with the real engine. [More](reference/testing.md#test-3)
**Check:** Review.

### 4. Every printer connector passes `PrinterKitConformance`
A connector replays its recorded sessions through `PrinterKitConformance`'s `ReplayServer` and passes the shared suite, plus its own tests through the mocks. [More](reference/testing.md#test-4)
**Check:** `swift test --package-path Packages/PrinterKit`.

## Snapshots and test plans

### 5. A screen is snapshot-tested where it branches
Snapshot the layout classes a screen branches at, as [`ui/snapshot-tests.md`](../ui/snapshot-tests.md) says. [More](reference/testing.md#test-5)
**Check:** Review; the snapshot suites.

### 6. A snapshot suite is skipped in the `Unit` plan
A new snapshot suite goes in `Unit.xctestplan`'s `skippedTests`, as a whole suite. [More](reference/testing.md#test-6)
**Check:** Review of `Unit.xctestplan`.

### 7. References are recorded on one device
Snapshot references are recorded on the iPhone 18 Pro Max simulator, arm64, and a change records only the snapshots it touches. [More](reference/testing.md#test-7)
**Check:** the snapshot suites.

## Lint tests

### 8. A rule a script can decide becomes a source-lint test
A rule that reading source can check becomes a test in `Gallery/Tests/SourceLintTests.swift`, its exceptions in `LintAllowlist.swift` with reasons; the allowlist only shrinks. [More](reference/testing.md#test-8)
**Check:** `SourceLintTests` and `GlossaryLintTests`; Review of any line added to `LintAllowlist.swift` or the glossary lint's allowlist.

## Commands
The commands for the app's tests, one package, a portable package on Linux, the accessibility audit, the repo check and the Mac checks before "ready": the [`run-tests`](../../.claude/skills/run-tests/SKILL.md) skill. Which CI jobs run when: CONV-24–26 in [`CONVENTIONS.md`](../../CONVENTIONS.md).
