# Snapshot tests

How the app's snapshot tests draw a screen, which sizes each screen snapshots, and what they cost. The layout classes and the rule that iPhone and iPad are designed together are forge D-25 and forge `docs/ui-design.md`, "Testing all sizes". Work and measurements: [forge-ios#199](https://github.com/h3ckman/forge-ios/issues/199), [#202](https://github.com/h3ckman/forge-ios/issues/202).

## How a snapshot is drawn
`TestSupport/Snapshot.swift` is the one helper, shared by the app's tests and the Gallery's ([`gallery.md`](gallery.md), "The matrix"). `Snapshot.render(view, in: layout)` hosts the view in a window of its own on the app's scene, shown but not made key, so lists, split views, inspectors, toolbars, alerts and sheets render. Size classes and appearance (and Increased Contrast) come from trait overrides on the hosting controller; the layout class (`\.workspaceLayout`) and Dynamic Type come from the environment. SwiftUI's animations are off (a `Transaction` with none). UIKit's stay on. They cost nothing measurable: at 100× speed (the window layer's `speed`) the plan took the same time, and switched off with `UIView.setAnimationsEnabled(false)` it saved about 1 s of 66 s while three of Create's camera snapshots kept the navigation bar the page hides with `.toolbar(.hidden)`. The picture is taken three frames after appearing (layout, then what the view presents and its `onAppear`), once any alert or sheet has finished its transition. It is drawn at 2×, under half the pixels of the simulator's 3×. `Snapshot.assert` compares it with `Snapshots/<name>.png` beside the calling test file: an unchanged picture encodes to the same bytes, so most snapshots pass on a byte comparison without decoding either image. Otherwise more than 2 % of pixels differing noticeably fails and writes `<name>.failed.png` beside the reference. A missing reference is recorded on the first run; commit it. On CI a recorded reference fails the run ("Check for new references" in `app.yml`), so a new snapshot can't pass without one. References are recorded on the iPhone 18 Pro Max simulator with iOS 27.2; CI runs them on that runtime (`SNAPSHOT_IOS` in `.github/workflows/app.yml`) and fails when the image doesn't have it. A pull request that changes the app's views but not the kit (ForgeUI, ForgeTokens, the Gallery, `TestSupport/`, the test plans) skips the Gallery's matrix; the nightly runs it.

The rules that keep a snapshot to its first frame:
- **Give the view its data before drawing it.** Await the model's load in the test (`await model.load()`), or pass the data in the way previews do (`SearchView(found:)`, `CreatePreviewHost`). No network: catalogue images stay placeholders (`loadsImages = false`).
- **Don't sleep.** If a view fills itself in from a `.task`, give it the data instead. The exceptions are what a framework shows on its own schedule. TipKit makes a tip eligible when it chooses: pass `until: { tip.shouldDisplay }`, a bounded wait counted in frames. The Gallery's alert cases wait with `until` for the alert in the snapshot's own window (`until` is given it) and present it with UIKit's animations off, so the alert and its dimming are in place the frame it's presented. Presented Liquid Glass (an alert, an adaptive popover) keeps endless `match-*` animations on its elements, so `render`'s wait for presentations runs to its limit of 120 frames, about two seconds, before such a picture is drawn. The test host starts TipKit with an empty store and Show tips off, so no tip appears unless its test asks with `Tips.showTipsForTesting([SomeTip.self])` (and hides it again after); never `showAllTipsForTesting()`, which outlives the test and puts tips into every later snapshot.
- **The plate canvas is a placeholder** (`drawsCanvas: false`). RealityKit and Metal don't draw into a snapshot.

**The alert cases don't run on CI.** The ten Gallery cases whose entry presents an alert on appear (`native.alerts` and `kit.delete-account`'s confirm, listed in `GallerySnapshotTests.presentingAlert`) are left out of the matrix when `CI=true`. The Forge test plan passes `CI` from the runner's environment, and it's empty on a Mac. On CI's macOS 27 runner the alert is in the snapshot's window, at full opacity, with nothing animating, and `drawHierarchy` reports a complete drawing, yet the picture holds only the page: no alert, no dimming. The alert's container is Liquid Glass (a portal, a backdrop and SDF layers), which that runner's capture leaves out. On a Mac with the pinned runtime the cases run and pass, so run them there when an alert's look changes (`GALLERY_SNAPSHOT_ONLY=native.alerts,kit.delete-account`). [#345](https://github.com/h3ckman/forge-ios/issues/345) stays open for a capture that works on CI. A failed alert case also writes `<name>.container.failed.png`, `<name>.alert.failed.png` and `<name>.snapshot-view.failed.png`, the same moment drawn three other ways, with a `DIAG-345` line.

## Which sizes a screen snapshots
| Snapshot | When |
|---|---|
| compact, expanded, compact with accessibility text (`accessibility3`), light | Every screen. |
| medium | The screen arranges itself differently at medium: a branch on `layout == .medium` or a split view that hides a column there (Workspace, Discover's home, Create's camera, Make a model). |
| large | The screen branches on `.large` (Make a model). |
| compact height | The screen branches on compact height (Workspace, Create's camera, Make a model and its review). |
| dark | The screen draws its own colours rather than the system's (Create, Discover's home, the welcome). |
| Each state | Once at compact, plus expanded where the state's layout changes (empty, sliced, a sheet). |

Every class is still designed and previewed (D-25): each screen has Xcode previews at all of them. A reference image is kept only where it can catch something the others can't. Shared `ForgeUI` components are drawn by the Gallery's matrix from its registry (iPhone Light and Dark, and iPad where a component's layout branches at the regular width; `accessibility3` and Increased Contrast aren't committed, Phase 0c draws them on demand), so screens built from them needn't repeat it. When a screen gains a branch on a class, it gains that snapshot in the same change.

## Adding a screen
1. Build its data in the test (a fixture, a preview store, or an awaited `load()`).
2. `@Test(arguments: Snapshot.Layout.screen)`, plus the extra layouts its branches need (`+ [.medium]`), then `Snapshot.assert(try await Snapshot.render(view, in: layout), named: "<screen>-\(layout.name)")`.
3. Run it once to record the references, look at each, and commit them.
4. Add the suite to `Unit.xctestplan`'s `skippedTests`: pull requests that touch no UI run without the snapshot suites (`CLAUDE.md`, Commands).

## What it costs
Measured on a full local run of the `Forge` plan on the iPhone 18 Pro Max simulator (Apple silicon Mac, Xcode 27.2), tests only:

| | Tests | References | Test time |
|---|---|---|---|
| Before (settle loop, every class, 3×) | 224 | 212 | 629 s |
| First frame ([#200](https://github.com/h3ckman/forge-ios/pull/200)) | 223 | 210 | 176 s |
| The size policy at 2× | 236 | 148 | about 81 s |
| Bytes compared before pixels ([#202](https://github.com/h3ckman/forge-ios/issues/202)) | 248 | 154 | about 72 s (86 s before, same tests) |

A snapshot now costs about 0.3 s, so a screen at its three default layouts adds about a second. The plan runs serially. Parallel testing was measured and is slower: xcodebuild runs Swift Testing's suites concurrently in one simulator clone rather than spreading them across clones, and suites that share app state fail ([`plans/done/fast-snapshots.md`](plans/done/fast-snapshots.md), step 3).

## swift-snapshot-testing, as tried
Not taken (2026-12-17): [`plans/done/snapshot-testing-library.md`](plans/done/snapshot-testing-library.md), and why in [`plans/ios-testing.md`](plans/ios-testing.md).

Point-Free's [swift-snapshot-testing](https://github.com/pointfreeco/swift-snapshot-testing) (MIT, which forge D-23 allows in tests) was tried on Library's snapshots at 1.19.7 ([#202](https://github.com/h3ckman/forge-ios/issues/202)):
- **Its own drawing** (`.image(size:traits:)` on a `UIHostingController`) lays the view out once and draws the layer at once, in a window with no scene: no safe area, and no Liquid Glass, so Library's toolbar buttons and search field were missing and buttons lost their tint. It was faster (0.15 s for the three empty-Library pictures against 0.9 s) because it waits for nothing, which is also why it misses what appears a frame later.
- **Drawing in the key window** (`drawHierarchyInKeyWindow: true`) restored the glass but still had no safe area, and resizes the app's own window, which later suites use.
- **Its only wait is a timed pause** (`.wait(for:on:)`).
- **Our drawing with its comparing** gave pictures identical to ours, and was faster only because it compares PNG bytes before decoding, which `Snapshot.assert` now does too.

