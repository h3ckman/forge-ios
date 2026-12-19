# The UI overhaul's Phase 2: the core flows in pictures

_2026-12-19 ([h3ckman/forge-ios#375](https://github.com/h3ckman/forge-ios/issues/375), part of [h3ckman/forge#212](https://github.com/h3ckman/forge/issues/212)). Frozen report: not updated after it merges. What each screen is built from is in the kept-current [`docs/ui/screens.md`](../ui/screens.md)._

## What was taken
- **26 snapshot references**, one per core view, committed beside their suites: `App/Tests/OverhaulLibrarySnapshotTests.swift` (8), `OverhaulDiscoverSnapshotTests.swift` (8) and `OverhaulCreateSnapshotTests.swift` (10), all three skipped in the `Unit` plan like every snapshot suite. Each is drawn on the iPhone 18 Pro Max simulator (iOS 27.2) in the compact window, Light, from the sample data of the screen's previews; the exceptions are named in the tables.
- **10 live shots** of the running app in demo mode with `-overhaul.rebuilt YES`, two with it off: what a snapshot can't show (the tab bar, the print bar, real thumbnails, the iPad's sidebar). They stay local, in `thingforge-captures/overhaul-phase-2/` beside the repos.
- **Branch:** `feat/overhaul-phase2-pictures`, cut from `feat/overhaul-phase2` at `c2f193e9`.

## Library
![Library: the root, a folder, a project, Get Info, the print sheet, Plates in Progress, the iPad sidebar, then the live shots](2026-12-19-overhaul-phase-2/library.jpg)

| Picture | Screen |
|---|---|
| `root-icons`, `root-list` at AX3 | [The root and the browser](../ui/screens.md#the-root-and-the-browser) |
| `root-sidebar` (iPad Pro 13-inch simulator, the large window) | [Library pages: the iPad sidebar](../ui/screens.md#project-page-folder-pages-get-info-the-print-sheet-plates-in-progress-save-location-the-ipad-sidebar) |
| `folder` (the path menu can't be drawn open), `project`, `info`, `print-sheet`, `plates-in-progress` | [Library pages](../ui/screens.md#project-page-folder-pages-get-info-the-print-sheet-plates-in-progress-save-location-the-ipad-sidebar) |
| `live-04`, `live-07`, `live-09` | Library in the tab bar with the print bar; the iPad's sidebar; Library with the switch off |

## Discover, the model page and Search
![Discover's home, a category, the model page, Search's landing, results and no results, then the live shots](2026-12-19-overhaul-phase-2/discover-search.jpg)

| Picture | Screen |
|---|---|
| `home`, `home` at AX3, `category` | [Discover's home, lists and categories](../ui/screens.md#discovers-home-lists-and-categories-the-sources-sheet) |
| `model-page` (an Original), `model-page-link-only` | [The model page](../ui/screens.md#the-model-page) |
| `search-landing` (four recent searches), `search-results`, `search-no-results` | [Search's landing, results and recent searches](../ui/screens.md#searchs-landing-results-and-recent-searches) |
| `live-01`, `live-02`, `live-05`, `live-06` | Discover with the print bar; a model opened from it; Search's landing (with the keyboard's first-run tip) and its results |

## Create, the camera and the plate
![Create's home, Describe It, the typing page, the camera, the scan, the plate, Preview, the G-code viewer, then the live shots](2026-12-19-overhaul-phase-2/create-plate.jpg)

| Picture | Screen |
|---|---|
| `home` and at AX3, `describe-it` | [Create home](../ui/screens.md#create-home) |
| `typing` (Round holder chosen) | [Typing page](../ui/screens.md#typing-page) |
| `camera-panel` (no camera, `drawsCamera: false`) | [Camera](../ui/screens.md#camera) |
| `scan-review`, `build-model` | [Scan flow and Build Model](../ui/screens.md#scan-flow-and-build-model) |
| `plate-inspector` (the expanded window: the phone's inspector sheet doesn't come up in a snapshot) | [The plate](../ui/screens.md#the-plate), [Inspector and hand-off](../ui/screens.md#inspector-and-hand-off) |
| `plate-preview` (SlicerKit's preview drawn with Metal) | [Preview](../ui/screens.md#preview) |
| `gcode-viewer` | [G-code viewer](../ui/screens.md#g-code-viewer) |
| `live-03`, `live-08`, `live-10` | Create with the print bar; Create on iPad; Create with the switch off |

## Before and after
- **Library** (`live-09` then `live-04`): before, an inline "Library" title menu, a search field and a segmented All · Models · Prints · Captures, cards with a "Project" badge over the thumbnail. After, a large title with its count, Select, Sort & View and Add in glass, the kinds as chips (Models, G-code, Scans), the badge as a chip under the name, Settings as a glass circle.
- **Create** (`live-10` then `live-03`): before, the camera page itself under a "Type" pill, with no camera on the simulator. After, a page: the camera hero card with Measure a Part and Scan an Object, then Generators, Start From and Continue; the camera opens as a cover.

## What only a device shows
- **The plate's canvas and the camera:** RealityKit and the camera don't draw in a snapshot, so both are placeholders; the G-code previews draw. A plate opened from a Library project wasn't taken live: the throwaway UI test that drove the app opened the print bar instead of the project.
- **The phone's plate inspector:** a sheet that doesn't come up in the snapshot's window; the picture is the iPad's column.
- **Menus drawn open:** Library's path menu and the title menus need a hand on the device.

## The device pass
Gathered from every Phase 2 section's "Not yet" in `screens.md`:
- **The camera (C2):** the live feed and its fade-in; LiDAR measuring and the depth overlay with Use; Scan's lenses, Macro and auto-macro; tap to focus and hold to lock; Camera Control's click and slides inside the cover; Object Capture and its X; photo flash and haptic; the cover's zoom from each hero button; the Action button running Open the Camera; Instruments (the frame rate, open to first frame).
- **The scan (C2):** Object Capture and building on the device.
- **The plate (C3):** Instruments at 120 Hz; the phone on its side and the iPad's arrangements by hand (on the 13-inch iPad in portrait the object list floats over the canvas's leading controls).
- **Not yet built:** the turning 3D hero (#220), "More by" as a shelf, Like (#376), where a Library file came from, Library's View in 3D (D1); Save To's callers (L2); callers passing the plate a zoom source (C3); one canvas for both plate modes (C3); the old `SearchView` and `SearchBrowseView` go with the switch (D3).

## What the pictures showed
Fixed here, each inside its screen's own file:
1. **Inset lists lost their inset at phone width** (`search-results`, `project`, `typing`): a readable-width margin of 0 replaced the inset list's own margins, so the groups ran edge to edge. `SearchResultsView`, `LibraryProjectPageView` and `TypingFormView` now pass nil below the readable width.
2. **Continue's See All was black in Library's List** (`root-list`), and a default button in a List row takes the row's tap: it's borderless now (`LibraryContinueCardView`).

Not fixed:
3. **Discover's hero card with no picture** draws the art's placeholder glyph in the middle of the card, behind the headline and summary, under a light top band (`home`; `DiscoverHeroCardView`, the art filling the whole `EditorialCard`). Real pictures cover it (`live-01`), so it shows only for a story with no picture.
4. **Get Info's View in 3D wraps to two lines** beside Print… at phone width (`info`; `LibraryInfoPageView`'s `ViewThatFits`).
5. **The plate's inspector column looks dimmed** on the expanded window (`plate-inspector`; `PlateEditorView`), possibly the snapshot's inactive window; worth a look on an iPad.
6. **Lengths show in inches** on a US-region simulator (`typing`, `camera-panel`): Automatic follows the region, as designed; worth knowing before the review.

## Known gaps
The kit's gaps `screens.md` lists, grouped:
- **Numbers:** `NumberEntry` can't be empty, carry a source badge or show "the process's value" (the typing page's sizes and the plate inspector's settings stay text fields and pickers).
- **G-code:** `LayerScrubber` has no lower bound and no key (`GCodeColorKeyView` is the app's).
- **Cards and capture:** `ModelCard` cuts its second line to one (Create's shelf tiles are the app's own); the capture tray styles buttons and toggles, not menus (held choices are context menus).
- **From Phase 1, still open:** `StatusHero`'s chips at accessibility sizes, `MetricStrip`'s clipped Fan label, `CameraTile` at accessibility sizes, `PersonalTouchEditor`'s photo, the welcome's hero at iPhone landscape.
