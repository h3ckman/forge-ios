# Plan: Snapshot tests on swift-snapshot-testing, all in ([h3ckman/forge-ios#209](https://github.com/h3ckman/forge-ios/issues/209))

**Status:** not taken (2026-12-17) · **Updated:** 2026-12-17

**Outcome:** not taken (Alex, 2026-12-17). The iOS testing review ([`../ios-testing.md`](../ios-testing.md), [#353](https://github.com/h3ckman/forge-ios/issues/353)) kept our own helper: moving would replace every reference while our helper still draws, and the library's open issues on iOS 27 would become ours. The record modes and failure attachments this plan wanted come into our helper instead (`ios-testing.md`, option B).

**Goal:** the snapshot tests use the iOS standard, Point-Free's [swift-snapshot-testing](https://github.com/pointfreeco/swift-snapshot-testing), for drawing as well as comparing and recording, so we stand on a convention every iOS developer and tool knows instead of keeping our own. Where the library falls short for this app, we fix it with the library itself: its own options and extension points first, then a change offered upstream, then a fork we own. Snapshots catch at least what they catch today, and a run is no slower than today's (about 72 s for the `Forge` plan).

**Why, and why it's safe to own:** it's the de facto standard (about 4,400 stars, maintained, and tools such as Prefire build on it). It's MIT: we may use it in a paid app, fork it, change it and keep the fork for good, keeping its copyright notice (forge D-23, D-38). It's a test dependency, so it never ships in the app. If it's abandoned or blocks us, the fork goes under `third_party/` with its licence.

**What the trial showed** ([#202](https://github.com/h3ckman/forge-ios/issues/202), [`snapshot-tests.md`](../../ui/snapshot-tests.md), "swift-snapshot-testing, as tried"): drawn by the library with only a size and traits, Library had no safe area and no Liquid Glass (toolbar buttons and search field missing). Drawn in the key window, the glass came back but not the safe area, and the app's window was resized. Its only wait is a timed pause, and it draws right after one layout pass. Our drawing with its comparing matched today's references byte for byte. These are the problems to solve, not reasons to stay off it.

## Steps, in order
| # | Step | Issue | State |
|---|---|---|---|
| 1 | **Decision** in forge: the iOS apps snapshot with swift-snapshot-testing, all in; Android uses its platform's standard (Paparazzi or Roborazzi, Apache-2.0) with the same size policy. | forge-ios#209 | not started |
| 2 | **Solve the drawing with the library.** Leads not yet tried: device configs (`ViewImageConfig`, which carries a safe area; one of our own for the iPhone 18 Pro Max and each layout class); `drawHierarchyInKeyWindow` with the key window restored after each snapshot; hosting in a window on the app's scene; a strategy built from its own pieces (`asyncPullback`, `Snapshotting.wait`) that waits for frames and for presentations to finish rather than for time; its Swift Testing trait (`.snapshots(record:)`). What the library lacks goes upstream as a PR, or into our fork. Proven on Library and Create's camera (glass, sheets, a hidden navigation bar) before the rest. | forge-ios#209 | not started |
| 3 | **Move every suite** to `assertSnapshot`, with references in the library's `__Snapshots__` layout. Each new reference is compared with today's before today's is deleted; any difference is explained (a real change) or fixed. `Snapshot.Layout` (which sizes a screen gets) stays ours. | forge-ios#209 | not started |
| 4 | **Use what it brings:** record modes (`missing`, `failed`, `all`, `never`) in the docs and CI; the reference, the new picture and the difference attached to a failing test, and uploaded by CI. | forge-ios#209 | not started |
| 5 | **Report and docs:** times before and after in [`snapshot-tests.md`](../../ui/snapshot-tests.md); our own drawing and comparing code removed; forge `docs/ui-design.md` and the log. | forge-ios#209 | not started |

**Later, on the same footing (each its own issue when it starts):** App Store screenshots drawn by the same strategies at 3× for every device and language; SwiftUI previews as the source of snapshots (Prefire or SnapshotPreviews' approach), since forge D-25 already asks for a preview at every class; VoiceOver snapshots (AccessibilitySnapshot, Apache-2.0); screenshots for docs, help and release notes regenerated from the code.

## How we'll know it's done
- `xcodebuild test … -testPlan Forge` on the iPhone 18 Pro Max simulator passes three runs in a row, in about 72 s or less.
- No snapshot suite calls our own drawing or comparing code; every assertion is `assertSnapshot`.
- `SNAPSHOT_TESTING_RECORD=failed` (or the library's equivalent) re-records only changed pictures, and a failing snapshot shows its difference in Xcode's report and in CI.
- Every reference was checked against today's before it replaced it.
