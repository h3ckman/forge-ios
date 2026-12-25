# How we test: the reference

**Status:** Current · **Updated:** 2026-12-24 · [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)

The examples, reasons and Apple sources behind the rules in [`testing.md`](../testing.md), one heading per rule that has more to say. The rules, their numbers and their checks live only there.

## TEST-1
**Swift Testing; XCTest only for UI tests** ([the rule](../testing.md#1-swift-testing-xctest-only-for-ui-tests))

Unit, snapshot and package tests use Swift Testing (`@Suite`, `@Test`, `#expect`). XCTest is only for UI tests that drive the app with `XCUIApplication`.
Examples: `Gallery/Tests/RegistryTests.swift:8`, `Packages/PrinterKit/Tests/PrinterKitTests/ConformanceTests.swift:18`; the XCTest files are `App/UITests/StoreScreenshots.swift`, `App/UITests/PlateKeyboardUITests.swift` (the plate's keys on an iPad simulator), `App/UITests/PlatePrintUITests.swift` (from the plate to Before Printing, run by hand) and `App/UITests/AccessibilityAuditUITests.swift` (the accessibility audit, run by the `Audit` plan), all in the `ForgeUITests` target, which the `Screenshots` scheme runs.

## TEST-2
**Fake at the seam, not below it** ([the rule](../testing.md#2-fake-at-the-seam-not-below-it))

A test replaces the smallest protocol the code under test talks to, and nothing deeper. The app's slicing tests fake `PlateSlicing` (`FakeSlicer`), never the engine; printer tests use a mock `Transport` or `HTTPClient`.
Examples: `App/Tests/SlicingTests.swift:217` (`FakeSlicer: PlateSlicing`), `Packages/PrinterKit/Tests/PrinterKitTests/Support/Mocks.swift:87` (`MockTransport`) and `:141` (`MockHTTPClient`).

## TEST-3
**Slicing correctness is SlicerKit's** ([the rule](../testing.md#3-slicing-correctness-is-slicerkits))

The app doesn't test what the engine produces: SlicerKit and its conformance kit do. The app tests its own flow with a fake (`TEST-2`) and runs one smoke test with the real engine, `App/Tests/EngineSmokeTests.swift`.

## TEST-4
**Every printer connector passes `PrinterKitConformance`** ([the rule](../testing.md#4-every-printer-connector-passes-printerkitconformance))

A connector replays its recorded sessions (plain JSON) through `PrinterKitConformance`'s `ReplayServer` and passes the shared suite, plus its own tests through the mocks. `pk-probe` checks a real printer, read-only. How to add one: [`Packages/PrinterKit/README.md`](../../../Packages/PrinterKit/README.md).

## TEST-5
**A screen is snapshot-tested where it branches** ([the rule](../testing.md#5-a-screen-is-snapshot-tested-where-it-branches))

Snapshot the layout classes a screen branches at, as [`ui/snapshot-tests.md`](../../ui/snapshot-tests.md) says.
Its previews: [SWIFTUI-3](../swiftui.md#3-every-app-view-has-previews).

## TEST-6
**A snapshot suite is skipped in the `Unit` plan** ([the rule](../testing.md#6-a-snapshot-suite-is-skipped-in-the-unit-plan))

A new snapshot suite goes in `Unit.xctestplan`'s `skippedTests`, as a whole suite: Xcode ignores single Swift Testing functions there. The `Forge` plan runs everything; `Unit` runs everything but the snapshots.
**Why:** CI runs `Unit` on a pull request that touches no UI path.

## TEST-7
**References are recorded on one device** ([the rule](../testing.md#7-references-are-recorded-on-one-device))

Snapshot references are recorded on the iPhone 18 Pro Max simulator, arm64. Other devices fail them. A change records and confirms only the snapshots it touches; CI runs the whole matrix.

## TEST-8
**A rule a script can decide becomes a source-lint test** ([the rule](../testing.md#8-a-rule-a-script-can-decide-becomes-a-source-lint-test))

When a rule can be checked by reading source, it becomes a test in `Gallery/Tests/SourceLintTests.swift`, with any exception in `LintAllowlist.swift`, each with its reason. The allowlist only shrinks. The lint scans `Packages/ForgeUI/Sources` and `Gallery/Sources`. The app's glossary lint, `App/Tests/GlossaryLintTests.swift`, checks every screen's text (`App/Sources` and `Extensions/`) for the glossary's banned words, with its allowlist and reasons in the test.
**Why:** a test fails the `Unit` plan every session and CI runs; a rule on a page doesn't.
