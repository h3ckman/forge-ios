# Snapshot tests

How the app's snapshot tests draw a screen, which sizes each screen snapshots, and what they cost. The layout classes and the rule that iPhone and iPad are designed together are forge D-25 and forge `docs/ui-design.md`, "Testing all sizes". Work and measurements: [forge-ios#199](https://github.com/h3ckman/forge-ios/issues/199), [#202](https://github.com/h3ckman/forge-ios/issues/202).

## How a snapshot is drawn
`TestSupport/Snapshot.swift` is the one helper, shared by the app's tests and the Gallery's ([`gallery.md`](gallery.md), "The matrix"). `Snapshot.render(view, in: layout)` hosts the view in a window of its own on the app's scene, shown but not made key, so lists, split views, inspectors, toolbars, alerts and sheets render. Size classes and appearance (and Increased Contrast) come from trait overrides on the hosting controller; the layout class (`\.workspaceLayout`) and Dynamic Type come from the environment. SwiftUI's animations are off (a `Transaction` with none). UIKit's stay on. They cost nothing measurable: at 100× speed (the window layer's `speed`) the plan took the same time, and switched off with `UIView.setAnimationsEnabled(false)` it saved about 1 s of 66 s while three of Create's camera snapshots kept the navigation bar the page hides with `.toolbar(.hidden)`. The picture is taken three frames after appearing (layout, then what the view presents and its `onAppear`), once any alert or sheet has finished its transition. It is drawn at 2×, under half the pixels of the simulator's 3×. `Snapshot.assert` compares it with `Snapshots/<name>.png` beside the calling test file: an unchanged picture encodes to the same bytes, so most snapshots pass on a byte comparison without decoding either image. Otherwise it compares them by its `Comparison`, as "What \"noticeably\" means" says, and a picture that fails writes `<name>.failed.png` beside the reference. A missing reference is recorded on the first run; commit it. On CI a recorded reference fails the run ("Check for new references" in `apple.yml`), so a new snapshot can't pass without one. References are recorded on the iPhone 18 Pro Max simulator with iOS 27.2; CI runs them on that runtime (`SNAPSHOT_IOS` in `.github/workflows/apple.yml`) and fails when the image doesn't have it. A pull request never runs the Gallery's matrix (`GalleryTests/GallerySnapshotTests`), since it flakes on CI's runner when it draws UIKit presentations ([#345](https://github.com/h3ckman/forge-ios/issues/345)): one that touches UI runs the `Forge` plan without it. The weekly run on `main` and a dispatch of `apple.yml` (its default `full` plan) run it, and a failed weekly run opens an issue titled "Weekly App run failed", or comments on the open one, linking the run and its `changed-snapshots` artifact. Run the matrix locally when a change touches the kit or the Gallery ([`gallery.md`](gallery.md), "The matrix").

The rules that keep a snapshot to its first frame:
- **Give the view its data before drawing it.** Await the model's load in the test (`await model.load()`), or pass the data in the way previews do (demo mode's sample projects written with a fixed date, as the Library suite does). No network: catalogue images stay placeholders (`loadsImages = false`).
- **Don't sleep.** If a view fills itself in from a `.task`, give it the data instead. The exceptions are what a framework shows on its own schedule. A model's picture drawn on the device (`ModelSnapshot`, off the main actor and slow in a Debug build) is another: note `ModelSnapshot.finishedCount` before rendering and pass `until: { ModelSnapshot.finishedCount > before }`. TipKit makes a tip eligible when it chooses: pass `until: { tip.shouldDisplay }`, a bounded wait counted in frames. The Gallery's alert cases wait with `until` for the alert in the snapshot's own window (`until` is given it) and present it with UIKit's animations off, so the alert and its dimming are in place the frame it's presented ([#345](https://github.com/h3ckman/forge-ios/issues/345)). Presented Liquid Glass (an alert, an adaptive popover) keeps endless `match-*` animations on its elements, so `render`'s wait for presentations runs to its limit of 120 frames, about two seconds, before such a picture is drawn. The test host starts TipKit with an empty store and Show tips off, so no tip appears unless its test asks with `Tips.showTipsForTesting([SomeTip.self])` (and hides it again after); never `showAllTipsForTesting()`, which outlives the test and puts tips into every later snapshot.
- **The plate canvas is a placeholder** (`PlateEditorView(…, drawsCanvas: false)`). Sampo3D's wgpu renderer, which draws the plate, View in 3D, the Quick Look preview and the G-code preview, draws into a `CAMetalLayer`, which the snapshot's `drawHierarchy` doesn't capture. Still pictures of models (`ModelSnapshot`, Sampo3D's CPU renderer) are plain images and do appear.

**The alert cases don't run on CI.** The ten Gallery cases whose entry presents an alert on appear (`native.alerts` and `kit.delete-account`'s confirm, listed in `GallerySnapshotTests.presentingAlert`) are left out of the matrix when `CI=true`. The `Forge` test plan passes `CI` from the runner's environment, and it's empty on a Mac. On CI's macOS 27 runner the alert is in the snapshot's window, at full opacity, with nothing animating, and `drawHierarchy` reports a complete drawing, yet the picture holds only the page: no alert, no dimming. The alert's container is Liquid Glass (a portal, a backdrop and SDF layers), which that runner's capture leaves out. On a Mac with the pinned runtime the cases run and pass, so run them there when an alert's look changes (`GALLERY_SNAPSHOT_ONLY=native.alerts,kit.delete-account`). [#435](https://github.com/h3ckman/forge-ios/issues/435) holds the diagnosis and a capture that works on CI ([#345](https://github.com/h3ckman/forge-ios/issues/345) is closed with a link to it). A failed alert case also writes `<name>.container.failed.png`, `<name>.alert.failed.png` and `<name>.snapshot-view.failed.png`, the same moment drawn three other ways, with a `DIAG-345` line.

## Which sizes a screen snapshots
The layouts are `Snapshot.Layout` in `TestSupport/Snapshot.swift`: compact (a phone, 393 × 852), compact height (a phone on its side), medium, expanded and large (iPads), compact with accessibility text (`accessibility3`), and compact and expanded in Dark. `Snapshot.Layout.screen` is compact, expanded and compact with accessibility text.

The screens' suites are the `Overhaul…SnapshotTests` files in `App/Tests/` (Printer, Library, Discover, Create, the shell, and the frame pages such as Settings), one picture per core view and state:

| Snapshot | When |
|---|---|
| compact, Light | Every view and state. |
| compact with accessibility text | Every view; the states whose layout changes at large text. |
| compact, Dark | Views that draw their own colors rather than the system's: Create's home, a generator's editor, the Live Activity and the Dynamic Island, the demo accessory. |
| expanded, medium or large | Views that arrange themselves differently on an iPad: the Printer dashboard's columns, Create's home beside its shelf, Library's root with the sidebar. |

**Light and Dark only.** The app has no themes: Settings › Appearance is Match Device, Light or Dark, and the camera and the 3D views stay dark. So there's no theme matrix; Dark is snapshotted where a view draws its own colors.

Every class is still designed and previewed (D-25): each screen has Xcode previews at all of them. A reference image is kept only where it can catch something the others can't. Shared `ForgeUI` components are drawn by the Gallery's matrix from its registry (iPhone Light and Dark, and iPad where a component's layout branches at the regular width; `accessibility3` and Increased Contrast aren't committed, they're drawn on demand at the polish pass's final gate), so screens built from them needn't repeat it. When a screen gains a branch on a class, it gains that snapshot in the same change.

## How it waits
After the first three frames, `render` waits for what the view presents (alerts, dialogs, popovers, sheets) to finish arriving, all the way up the chain. A presentation counts as settled once the chain has stayed put, with nothing in the window still animating, for 6 frames in a row, or 15 while nothing is presented yet, since a slow runner can start a presentation asked for on appear late. The wait gives up after 120 frames, about two seconds at 60 Hz.

`until` waits longer, for what a framework shows on its own schedule: it checks its condition every frame, at most 5 s by default (`timeout`), then waits three frames more. The Gallery's alert cases pass a 15 s `timeout` and an `until` that holds once an alert is presented in the snapshot's own window ([#345](https://github.com/h3ckman/forge-ios/issues/345)). `until` is first asked once the wait for presentations is over, so it finds the alert rather than timing its arrival. After an `until` wait, `render` waits again for the presentation to finish arriving, so the alert's dimming and the page's tint have settled before it draws, and runs `then:` on the window just before drawing. When an alert case fails, its test prints `DIAG-345` with when the alert was found, or that it never was, and what the window held before drawing.

## What "noticeably" means
A pixel differs when any color channel moves by more than 8 of 255. What fails depends on the comparison (`Snapshot.Comparison`):
- **The app's check, `.strict`** (`AppSnapshot.assert`): the picture is cut into squares of 16 by 16 pixels (8 points at 2×, about one letter), and a square with more than 8 differing pixels fails. The failure says how many squares changed and where the first is (`… 3 of its 16-pixel squares changed (more than 8 pixels each), the first at x 120, y 344 points`). A change a person would see, a color, a swapped row or a missing line of text, changes many pixels in one place, so it fails, however small a share of the picture it is; `SnapshotCheckTests` proves each of the three ([#407](https://github.com/h3ckman/forge-ios/issues/407)). A picture that passes without matching byte for byte prints how close it came (`… its most changed 16-pixel square has 0 differing pixels`).
- **The noise it allows:** on this Mac (Xcode 27.2, the iPhone 18 Pro Max simulator, iOS 27.2), when the check was built ([#445](https://github.com/h3ckman/forge-ios/pull/445), [#432](https://github.com/h3ckman/forge-ios/issues/432)), every app picture that still matched had 0 differing pixels in its worst square, so 8 is a wide margin. CI's runner has drawn details differently before; if it draws noise this Mac doesn't, the numbers it prints decide whether to change them.
- **The Gallery's check, `.pixelShare(0.02)`**: more than 2 % of the pixels differing fails, and the failure gives the share (`… 40 % of pixels differ`). It lets a stale accent or a swapped row pass, so it moves to `.strict` after the overhaul ([#434](https://github.com/h3ckman/forge-ios/issues/434)). A missing presentation fails at nearly 100 % in Light, where the alert's dimming covers the whole page, and less in Dark (#351's runs gave 99 % and 40 %).

**Pictures that move on their own fail `.strict`:** anything that reads the wall clock, a live printer, or an animation's phase. Give it a fixed value in the test: `\.printerClockNow`, `\.printActivityNow` and `\.timeZone` for times; for the demo printer, `DemoPrinter(clock:)` attached with `PrinterStore.attach(_:address:as:)` and the store's own `clock` (the temperature chart's readings); `PrinterStore.doctorPreview(now:)` for printer health. The kit's own motion is stopped for every app snapshot (`AppSnapshot.render`), as for the Gallery's, so a breathing symbol is drawn at rest.

## Reading and accepting a failure
Reading a failed snapshot, and accepting it only when the change is intended: the [`snapshots`](../../.claude/skills/snapshots/SKILL.md) skill; the device they're recorded on: [TEST-7](../conventions/testing.md#7-references-are-recorded-on-one-device).

## What CI keeps
`apple.yml`'s test job keeps two artifacts:
- **Keep changed snapshots** uploads the `.failed.png` files of the app and the Gallery (`App/Tests/Snapshots/`, `Gallery/Tests/Snapshots/`), an alert case's three extra drawings among them, as `changed-snapshots` when a run fails or is cancelled. They're kept 14 days.
- **Keep the test results** uploads `Forge.xcresult` as `test-results` on every run, kept 5 days. Each test's timing is in it: `xcrun xcresulttool get test-results tests --path Forge.xcresult`.

Fetch one with `gh run download <run> --repo h3ckman/forge-ios --name changed-snapshots --dir <a folder outside the repo>`. Copy any picture worth keeping outside the repo before it expires.

## Adding a screen
The steps, with the layouts and the `Unit` plan's skip list: the [`snapshots`](../../.claude/skills/snapshots/SKILL.md) skill.

## What it costs
Measured on a full local run of the `Forge` plan on the iPhone 18 Pro Max simulator (Apple silicon Mac, Xcode 27.2), tests only:

| | Tests | References | Test time |
|---|---|---|---|
| Before (settle loop, every class, 3×) | 224 | 212 | 629 s |
| First frame ([#200](https://github.com/h3ckman/forge-ios/pull/200)) | 223 | 210 | 176 s |
| The size policy at 2× | 236 | 148 | about 81 s |
| Bytes compared before pixels ([#202](https://github.com/h3ckman/forge-ios/issues/202)) | 248 | 154 | about 72 s (86 s before, same tests) |

On CI, the full plan's run for [#351](https://github.com/h3ckman/forge-ios/pull/351) (job 50184038816) took a 7.2-minute build, the app's 265 tests in 451 s and the Gallery's 1169 cases in 975 s: a 44-minute job, so the job's limit (`timeout-minutes` in `.github/workflows/apple.yml`) is 55.

A snapshot now costs about 0.3 s, so a screen at its three default layouts adds about a second. The plan runs serially. Parallel testing was measured and is slower: xcodebuild runs Swift Testing's suites concurrently in one simulator clone rather than spreading them across clones, and suites that share app state fail ([`plans/done/fast-snapshots.md`](../plans/done/fast-snapshots.md), step 3).

## swift-snapshot-testing, as tried
Not taken (2026-12-17): [`plans/done/snapshot-testing-library.md`](../plans/done/snapshot-testing-library.md), and why in [`plans/ios-testing.md`](../plans/ios-testing.md).

Point-Free's [swift-snapshot-testing](https://github.com/pointfreeco/swift-snapshot-testing) (MIT, which forge D-23 allows in tests) was tried on Library's snapshots at 1.19.7 ([#202](https://github.com/h3ckman/forge-ios/issues/202)):
- **Its own drawing** (`.image(size:traits:)` on a `UIHostingController`) lays the view out once and draws the layer at once, in a window with no scene: no safe area, and no Liquid Glass, so Library's toolbar buttons and search field were missing and buttons lost their tint. It was faster (0.15 s for the three empty-Library pictures against 0.9 s) because it waits for nothing, which is also why it misses what appears a frame later.
- **Drawing in the key window** (`drawHierarchyInKeyWindow: true`) restored the glass but still had no safe area, and resizes the app's own window, which later suites use.
- **Its only wait is a timed pause** (`.wait(for:on:)`).
- **Our drawing with its comparing** gave pictures identical to ours, and was faster only because it compares PNG bytes before decoding, which `Snapshot.assert` now does too.
