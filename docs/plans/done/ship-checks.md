# Plan: Ship's checks: an accessibility audit and a stricter snapshot check ([h3ckman/forge-ios#432](https://github.com/h3ckman/forge-ios/issues/432))

**Status:** done (2026-12-24) · **Updated:** 2026-12-24 · **Part of:** the UI overhaul's last gate, step 7 of forge's [Phase 3](https://github.com/h3ckman/forge/blob/main/docs/plans/done/ui-overhaul/phase-3.md) ([h3ckman/forge#212](https://github.com/h3ckman/forge/issues/212))

**Outcome:** landed in [h3ckman/forge-ios#445](https://github.com/h3ckman/forge-ios/pull/445). What lasts: [`ui/snapshot-tests.md`](../../ui/snapshot-tests.md), and the audit in the `run-tests` skill.

**Goal:** the overhaul's last gate has real checks. An accessibility audit, contrast included, runs over the app's rebuilt screens in Light, Dark and Increase Contrast. The app's snapshot check fails on a changed accent, a swapped row or a missing line of text. The flaky and broken UI tests become deterministic. A verifier can then run the full snapshot pass and the audit at one SHA, and Alex can do his device pass on that build.

## Steps, in order
Each item is test first: the failing test is committed and seen red, then the code that makes it pass ([`testing.md`](../../conventions/testing.md); Alex, 2026-12-23).

| # | Step | Issue | State |
|---|---|---|---|
| 1 | The stricter snapshot check: tests for an accent, a row and a line, red; the check; the app's references it then fails, looked at and re-recorded or filed | [h3ckman/forge-ios#407](https://github.com/h3ckman/forge-ios/issues/407) | done |
| 2 | Fixed clocks: printer health's "Checked …" line and the Lock Screen's countdown | [h3ckman/forge-ios#432](https://github.com/h3ckman/forge-ios/issues/432) | done, with the printer's chart and demo printer too |
| 3 | The plate's keyboard UI test on the rebuilt plate | [h3ckman/forge-ios#431](https://github.com/h3ckman/forge-ios/issues/431) | done |
| 4 | The accessibility audit, its plan and allowlist; real findings fixed or filed | [h3ckman/forge-ios#432](https://github.com/h3ckman/forge-ios/issues/432) | done: findings filed under [#442](https://github.com/h3ckman/forge-ios/issues/442) and accepted by name; Light's Dynamic Type and clipped text report without gating |
| 5 | The Gallery: the Photos sheet's stand-in, the toolbar dialog's anchor wait, the alert cases | [h3ckman/forge-ios#381](https://github.com/h3ckman/forge-ios/issues/381), [h3ckman/forge-ios#345](https://github.com/h3ckman/forge-ios/issues/345) | done: the stand-in; the dialog filed as [#444](https://github.com/h3ckman/forge-ios/issues/444); the alerts filed as [#435](https://github.com/h3ckman/forge-ios/issues/435) |
| 6 | Docs pass, review, draft PR | [h3ckman/forge-ios#432](https://github.com/h3ckman/forge-ios/issues/432) | done |

Step 1 goes first: it decides which references the later steps re-record.

## Interfaces

### The snapshot check (`TestSupport/Snapshot.swift`)
The comparison becomes a named type, and the app's tests use the strict one. The Gallery keeps today's check this wave: its 1,172 references can only be confirmed by the full matrix, which isn't run locally, and the Gallery is frozen.

```swift
extension Snapshot {
    /// How a picture is compared with its reference.
    enum Comparison: Sendable {
        /// Fails when more than `share` of the pixels differ by more than 8 of 255 in any
        /// channel. The Gallery's check: 0.02.
        case pixelShare(Double)
        /// Fails when any `tile`×`tile`-pixel square holds more than `pixelsPerTile` differing
        /// pixels (more than 8 of 255 in any channel). A change that means something (a color,
        /// a row, a line of text) changes many pixels in one place; rendering noise doesn't.
        case tiles(size: Int, pixelsPerTile: Int)

        /// The app's check. Its numbers come from step 1's measurement.
        static let strict = Comparison.tiles(size: 16, pixelsPerTile: 8)
    }

    /// Unchanged for its callers; `tolerance:` becomes `comparison:`, which nobody passes today.
    static func assert(_ image: UIImage, named name: String, comparison: Comparison = .pixelShare(0.02),
                       file: StaticString = #filePath) throws

    /// How many pixels differ in each square, for `compare` and for the tests that prove the check.
    nonisolated static func tiles(differing a: [UInt8], _ b: [UInt8], width: Int, size: Int) -> (counts: [Int], columns: Int)
}
```

- **The app's call sites** (14 lines in `App/Tests`) call `AppSnapshot.assert(_:named:)`, which passes `.strict`. That's the only call-site change. Test names stay as they are.
- **A failure** writes `<name>.failed.png`, as today, and its message names the changed tiles' count and the first one's position in points ("3 tiles changed, the first at x 120, y 344"), so the eye knows where to look. `.gitignore` already covers `*.failed.png`.
- **Why tiles, not a lower share:** a missing line of caption text is about 0.3 % of a compact picture at 2×, and a tinted button less, so a share low enough to catch them sits within a host's anti-aliasing noise on a busy screen. A tile counts where the change is.
- **The numbers:** 16 pixels is 8 points at the app's 2×, about one glyph. Before choosing, step 1 measures the noise: every app reference re-drawn on this Mac against its committed picture, with the largest differing-pixel count per tile and in total reported. The switch-on found CI's pictures and this Mac's identical or within a few pixels ([h3ckman/forge-ios#345](https://github.com/h3ckman/forge-ios/issues/345)'s comments). `pixelsPerTile` is set at about four times the worst measured noise, and the measurement goes in [`snapshot-tests.md`](../../ui/snapshot-tests.md) with the numbers.
- **Stable across simulators:** references stay recorded on the iPhone 18 Pro Max simulator, iOS 27.2 (TEST-7). The check isn't meant to pass on other devices.

### Fixed clocks
Both follow the dashboard's `\.printerClockNow`: an environment value that's nil in the app (read the real clock) and a fixed date in snapshot tests, with `\.timeZone` fixed beside it.

- **Printer health's "Checked …" line** (`App/Sources/Printer/Doctor/PrinterHealthPageView.swift:93`): the time is formatted with the environment's `\.timeZone`, not the device's, and the snapshot test builds its diagnosis with a fixed `generatedAt`. `checked(_:)` takes the time zone as a parameter, so its unit test fixes it too.
- **The Lock Screen's countdown** (`Packages/LiveActivityShared/Sources/LiveActivityShared/PrintActivityAnswerView.swift:12–17`): a new `@Entry var printActivityNow: Date?` in LiveActivityShared. When it's set, the countdown draws the time left at it as still text (`CountdownText`, `frozenCountdown(from:to:)`), since a timer paused at a date before today draws as finished, and `countsDown(_:now:)` compares with it. As built, the Dynamic Island's `TimeLeftText` shares `CountdownText`. Live Activities never set it, so they behave as today. This is LiveActivityShared, not ForgeUI; it's outside the brief's "What you own", so it needs Manager · Forge's OK with this spec.

### The plate's canvas id
`PlateCanvas` (`Packages/ModelViewer/Sources/ModelViewer/Canvas/PlateCanvas.swift:43`) gets `.accessibilityIdentifier("plate.canvas")` (SWIFT-9), set where the app places it if `ModelViewer` shouldn't name the app's area: `App/Sources/Plate/`. The test finds the canvas by that id, and the object list and the inspector by their columns' navigation bars, left and right of the canvas's middle. As built, no other id was needed: an id on a whole column would land on every element in it.

### The accessibility audit
- **Where it lives:** `App/UITests/AccessibilityAuditUITests.swift`, an XCTest UI test (TEST-1) in the `ForgeUITests` target, run by a new plan, `Audit.xctestplan`, added to the `Screenshots` scheme beside `StoreScreenshots.xctestplan` (a scheme edit, no new scheme). `Audit` selects only the audit's class; `StoreScreenshots` adds the audit's class to its `skippedTests`, so the store's pictures never run it.
- **The looks:** each run audits one look, named in `AUDIT_LOOK` (`light`, `dark` or `light-contrast`), passed as `TEST_RUNNER_AUDIT_LOOK`, the way `tools/store/screenshots.sh` passes `SCREENSHOT_APPEARANCE`. The simulator is set before each run with `xcrun simctl ui <udid> appearance light|dark` and `xcrun simctl ui <udid> increase_contrast enabled|disabled`; `StoreScreenshots.swift` records that switching the appearance from inside a test doesn't reach the app reliably, and `XCUIDevice` has no Increase Contrast switch (Xcode 27.2's `XCUIDevice.h` lists only `appearance`). The test checks the look took, `XCUIDevice.shared.appearance` and `UIAccessibility.isDarkerSystemColorsEnabled` in the runner on the same simulator, and fails with what it expected if not: no audit in the wrong look.
- **The three looks:** Light, Dark, and Light with Increase Contrast. `ui-style.md` rules 41 and 45 ask for 4.5:1 text in Light and Dark and legibility with Increase Contrast; Dark with Increase Contrast is a fourth run only if Manager · Forge wants it (about a third more time).
- **One command** runs the three: `tools/audit/run.sh <simulator udid>`, which builds for testing once and runs `test-without-building` three times, each after its `simctl ui` lines, and prints each look's result. It's the shape of `tools/store/screenshots.sh`. `tools/` isn't in the brief's "What you own", so this needs Manager · Forge's OK too.
- **Audit types:** `.all` iOS has: contrast, element detection, hit region, sufficient element description, Dynamic Type, text clipped, trait ([`XCUIAccessibilityAuditType`](https://developer.apple.com/documentation/xcuiautomation/xcuiaccessibilityaudittype); Xcode 27.2's `XCUIAccessibilityAuditTypes.h`). Contrast in all three looks; the others in Light only, since they don't change with the look. As built, Light's Dynamic Type and clipped-text audits find different elements from run to run, so they run in a test of their own, `testUnsteadyChecksReport`, on a fresh install, and print their findings without gating ([h3ckman/forge-ios#450](https://github.com/h3ckman/forge-ios/issues/450), [#451](https://github.com/h3ckman/forge-ios/issues/451)). Everything else gates.
- **The allowlist:** `App/UITests/AuditAllowlist.swift`, like `Gallery/Tests/LintAllowlist.swift`: each entry names the screen, the look, the audit type and the element (its id, or its label when it has none, with digits, month names and AM/PM masked), and gives the sub-issue of [h3ckman/forge-ios#442](https://github.com/h3ckman/forge-ios/issues/442) that tracks its fix. A finding whose element is gone is matched by the audit's message, at most as many times as it was found. An entry that matches nothing in a run of its look fails, so the list only shrinks. Every other finding fails the test, with the line that would accept it. `run.sh` reinstalls the app before each run, so one run's slice doesn't change the next one's screens.
- **Driving the app:** demo mode (`-demo.enabled YES`), launched once per look, walking the screens below in order with the ids and labels `StoreScreenshots` and `PlateKeyboardUITests` already use. Where a screen can't be found by an existing id, it gets one in `App/Sources/`, by SWIFT-9, and the PR lists each.

## The screens the audit covers
On the iPhone 18 Pro Max simulator, iOS 27.2, in demo mode:

| Screen | How the test gets there |
|---|---|
| Discover's root | its tab |
| Create's root | its tab |
| Library's root | its tab |
| Printer's dashboard while printing | its tab; demo mode's printer is printing |
| A model page | Library › the sample project › its model |
| The plate in Prepare | the sample project's Print… |
| The plate in Preview | Slice, then the mode switch's Preview; it slices on the simulator with the real engine, as `StoreScreenshots` does |
| The preflight sheet | Print from Preview; never a real printer, demo mode's simulated one |
| Settings | from its button on Library's root |
| Printer Health | from the dashboard |

The Gallery's registry-wide audit isn't in this change: it needs a UI test that launches the Gallery app, its bundle ID read from the build ([`ios-testing.md`](../ios-testing.md), *Later*), and an audit per entry (about 300 entries, tens of minutes). It goes in an issue for after the overhaul. The iPad's layouts are a second device in the same issue.

## Examples
- **A changed accent:** the test draws a reference view with `.tint(.orange)` and compares a `.tint(.blue)` one: `.pixelShare(0.02)` passes it, `.strict` fails it. A swapped row: two `LabeledContent` rows, then the same rows swapped. A missing line: a `VStack` of three caption lines, then two. Each is a Swift Testing test in `App/Tests/SnapshotCheckTests.swift`, in the `Unit` plan (it draws, but compares in memory and writes no reference). Each also proves that the same picture drawn twice passes `.strict`.
- **An audit finding:** `performAccessibilityAudit` on Library's root in Dark reports "Contrast nearly passed" on an element; the test fails with `Library's root, dark: contrast on 'library.storage.footnote': …`. It's fixed in the view, or listed with its reason and filed.
- **A fixed clock:** `health` draws "Checked 10:42 from klippy.log and moonraker.log." on any day, in any host time zone.

## Run times, plans and CI
| Check | Plan | When | Time (estimate; the PR gives the measured ones) |
|---|---|---|---|
| `SnapshotCheckTests` | `Unit` and `Forge` | every run of those plans | a few seconds |
| The app's snapshot suites, strict | `Forge` | as today: a PR into `main` when marked ready, weekly on `main` | as today, about 7.5 min of app tests; the tile count is one more pass over pixels already decoded, under 50 ms a picture |
| The accessibility audit | `Audit`, `Screenshots` scheme | on demand and by a verifier at a gate, never on a PR | about 3–4 min a look, 10–12 min for the three, plus one build |
| `PlateKeyboardUITests` | `StoreScreenshots` | on demand, on an iPad simulator | about 45 s |

**The CI line the audit would need,** for Engineer · forge-ios CI, not built here: a `workflow_dispatch` input to `apple.yml`, `plan=audit`, whose job creates an iPhone 18 Pro Max simulator and runs `tools/audit/run.sh <udid>`, keeping the result bundles. It's not in this PR: `.github/` isn't this session's, and the verifier runs the audit on the Mac at Ship.

## The Gallery's leftovers
- **The Photos sheet** (`native.photo-file-pickers--photos-sheet`, [h3ckman/forge-ios#381](https://github.com/h3ckman/forge-ios/issues/381)): iOS draws the picker out of process, with a first-run banner on a new simulator. Under `\.isGallerySnapshot` (already how the file importer's variant skips presenting), the entry presents a stand-in sheet instead: a titled `NavigationStack` with a grid of placeholder tiles and the note "Stand-in for iOS's Photos picker". Its reference is re-recorded after looking. On the device and in the Gallery app the real picker shows, as now.
- **The toolbar confirmation dialog** (`native.confirmation-dialogs--toolbar--full--iphone-light-system`, [h3ckman/forge-ios#381](https://github.com/h3ckman/forge-ios/issues/381) and [h3ckman/forge-ios#345](https://github.com/h3ckman/forge-ios/issues/345)): planned as a wait until the dialog sits beside its button. As built, no wait helps: it lands at the top left in about half the runs, and a 15 s wait, a 0.5 s delay and waiting for the button's frame didn't move it. Filed as [h3ckman/forge-ios#444](https://github.com/h3ckman/forge-ios/issues/444); the case is left out of the matrix (`GallerySnapshotTests.unsettled`), its reference is the anchored picture, and `SystemUISnapshotTests` checks it as a known intermittent issue.
- **The ten alert cases left out on CI** ([h3ckman/forge-ios#345](https://github.com/h3ckman/forge-ios/issues/345)): filed, not fixed. CI's macOS 27 runner draws the window without the alert, though the alert is in it at full opacity; the remaining diagnosis needs CI runs, which this change doesn't spend. They stay out on CI (the code's comment already says why) and run on the Mac, where they pass, and the Ship verifier runs them there with `GALLERY_SNAPSHOT_ONLY=native.alerts,kit.delete-account`. [h3ckman/forge-ios#435](https://github.com/h3ckman/forge-ios/issues/435) holds the diagnosis and the three captures already in the code; [h3ckman/forge-ios#345](https://github.com/h3ckman/forge-ios/issues/345) is closed with a link to it.

## Non-goals
- New features; any change to what a screen shows, apart from the accessibility ids above and fixes for real audit findings.
- The Gallery's own snapshot check moving to `.strict` (an issue, for after the overhaul, when the full matrix can be confirmed on CI).
- The Gallery's registry-wide audit, an iPad audit and VoiceOver checks with `XCUIVoiceOverService` (one issue).
- `.github/`, `Config/`, package pins, ForgeUI's sources; Swift Testing for UI tests (it waits for Xcode 27.3, TEST-1).
- Esc and Delete on the plate ([h3ckman/forge-ios#397](https://github.com/h3ckman/forge-ios/issues/397)): they stay non-strict expected failures.

## Asked of Manager · Forge with this spec
1. **LiveActivityShared's clock** (`Packages/LiveActivityShared`) and **the canvas id**, if it's set in `Packages/ModelViewer` rather than at the app's call site: outside the brief's files. Recommended: allow both, the smallest change that fixes the clock and the id. If not: the countdown stays on the real clock, filed.
2. **`tools/audit/run.sh`**: outside the brief's files. Recommended: allow it; without it, the three looks are three commands each time and the CI line has nothing to call.
3. **The Gallery stays on `.pixelShare(0.02)`** this wave, with an issue. Recommended: yes, since moving it needs the full matrix.
4. **The alert cases filed, not fixed.** Recommended: yes; fixing them costs CI runs to diagnose.
5. **Three looks, not four.** Recommended: Light, Dark, Light with Increase Contrast.

## How we'll know it's done
- `SnapshotCheckTests` passes, and its red run before the check changed is in the PR body.
- The `Forge` plan's app snapshot suites pass under `.strict` on the iPhone 18 Pro Max simulator, iOS 27.2; each reference re-recorded is named in the PR with what changed in it.
- `tools/audit/run.sh <udid>` passes the three looks, and the allowlist has a reason on every line.
- `PlateKeyboardUITests` passes on an iPad simulator, named with its iOS version.
- `GALLERY_SNAPSHOT_ONLY=native.photo-file-pickers,native.confirmation-dialogs` passes five runs in a row on a fresh simulator.
- `./scripts/check.sh` and forge's docs check pass.

<!-- When it's finished: set **Status:** done (<date>), add the line below, move anything lasting into a decision or a kept-current doc, and move this file to docs/plans/done/ (git mv). Never delete a plan. -->
<!-- **Outcome:** <what landed, what didn't, where it lives now> -->
