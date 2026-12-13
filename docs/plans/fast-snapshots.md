# Plan: Snapshot tests that cost seconds per screen ([h3ckman/forge-ios#199](https://github.com/h3ckman/forge-ios/issues/199))

**Status:** in progress (started 2026-12-13) · **Updated:** 2026-12-13

**Goal:** a full local test run well under 5 minutes, and a new screen's snapshots costing seconds, so the suite stays fast as screens are added. Snapshots catch what they catch today, and every class is still designed and previewed (forge D-25).

**Where the time goes (2026-12-13):** a full local run is about 690 s: about 70 s of build and 622 s for 224 tests. Snapshots are 85–90 % of the test time, with 212 reference images. Each picture waits at least 1 s and then polls every 150 ms until it stops changing. Discover and the tab bar sleep up to 3 s more, and the suites run one at a time.

## Steps, in order
| # | Step | PR | State |
|---|---|---|---|
| 1 | **First frame.** One helper, `App/Tests/Snapshot.swift`, replaces the copies (Workspace's settle loop, Discover's scrolled renderer, the tab bar's). SwiftUI's animations are off (a `Transaction` with none), and data is in place before the view is drawn: Search takes results in hand the way previews do (`SearchView(found:)`). The picture is taken three frames after appearing, with no sleeps. The only wait left is a bounded one, counted in frames, on TipKit's eligibility, which the framework decides on its own schedule. The plate canvas is already a placeholder in snapshots. UIKit's animations stay on: with `UIView.setAnimationsEnabled(false)`, Create's camera page sometimes kept the navigation bar it hides. References are unchanged, which shows the pictures are the same. | [#200](https://github.com/h3ckman/forge-ios/pull/200) | done: tests 629 s → 176 s |
| 2 | **A matrix policy.** By default a screen snapshots compact, expanded and compact with accessibility text, in light mode. Medium, large, compact height and dark mode are snapshotted only where the screen's layout or colours branch there. Shared `ForgeUI` components get the full matrix once. Written in forge `docs/ui-design.md` and `docs/snapshot-tests.md` here; references pruned to match; pictures drawn at 2× instead of the device's 3×. | | in progress |
| 3 | **Parallel again.** The snapshot plan runs on parallel simulator clones; several full runs with no flakes. | | |
| 4 | **Report.** Suite time, per-suite times and image count before and after, in `docs/snapshot-tests.md` and forge's log. | | |

**Not taken:** Point-Free's `swift-snapshot-testing` (MIT, which D-23 allows in tests). Its SwiftUI strategies draw a view controller, so for sheets, inspectors and tab bars we'd still host in a key window ourselves. Comparing and recording are about 50 lines here, and the time goes on waiting, not on comparing. Adopting it would rename and re-record all 212 references for no speed gain.

## How we'll know it's done
- `xcodebuild test … -testPlan Forge` on the iPhone 18 Pro Max simulator finishes well under 5 minutes, build included, with every snapshot passing, three runs in a row.
- No snapshot waits on the clock: the only `Task.sleep`s left in snapshot suites wait for a store's data before the view is drawn.
- A new screen's snapshot test takes about a second per picture (`docs/snapshot-tests.md`, "Adding a screen").
