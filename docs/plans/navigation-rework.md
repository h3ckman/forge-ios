# Plan: tabs and navigation, reworked ([h3ckman/forge-ios#119](https://github.com/h3ckman/forge-ios/issues/119))

**Status:** Draft, iterating with Alex (started 2026-12-12) · **Updated:** 2026-12-12

**Goal:** every tab has one job a person can say in a sentence; slicing and models have a clear home; nothing asks for setup before it's needed (D-36); Search works both everywhere and on the screen you're on; Create keeps its camera and gains a plain typing path and a full-screen camera. Nothing here changes app code until Alex picks the options below.

Screenshots for this plan (demo mode, iPhone 18 Pro Max and iPad Air 13", iOS 27.2 simulators): [`reports/2026-12-12-navigation-audit/`](../reports/2026-12-12-navigation-audit/).

## 1. What's there today
Tabs: **Discover · Create · Projects · Printer**, plus **Search** (`Tab(role: .search)`); Settings from a gear on every tab's root (`RootView.swift`). Sidebar-adaptable `TabView`: a floating tab bar on iPhone, the iPadOS top tab bar on iPad (the sidebar is one tap away).

| Tab | What it does now | How people get there | Overlaps |
|---|---|---|---|
| **Discover** | Catalogue home: story cards, NASA Featured, Simple shapes, Recent projects, Saved, categories; model pages with fit, licence, *Open in Workspace*, *Add to Projects* | First tab | *Recent projects* and *Saved* are a second Projects; no search field of its own (Search tab does it) |
| **Create** | Live camera, five modes (Measure · Scan · Describe · Hybrid · Custom), AI chip, panel with description, dimensions, photos, Save; *Import* and *Start with a test cube* open the Workspace | Second tab | *Import* is a Projects/slicing job; Describe and Hybrid both show a describe bar that does different things |
| **Projects** | The projects folder as groups, projects, Unsorted; a project is a file list (G-code with time and filament, models); tap a model → Workspace | Third tab; share sheet's "Show Projects" | Its own `.searchable` *and* the Search tab; Printer also lists G-code |
| **Printer** | Status, health and doctor, temperatures, controls, files, send G-code, preflight | Fourth tab; Live Activity | G-code files overlap Projects |
| **Search** | Help topics before a query; then catalogue sources, projects and help, grouped by source | Search tab | Projects' search; no printer files, captures or settings |
| *(Workspace)* | The plate: Prepare, Slice, Preview, Print/Export. A full-screen cover | Create › Import, a model in a project, Discover's *Open in Workspace*, Shortcuts | **No tab or button says "slice"**: the beta bar's main flow has no home |
| *(Settings)* | Printers, AI, storage, notifications, demo, licences | Gear on each tab | — |

**What the audit found**
1. **Slicing has no front door.** The Workspace, where the app's core flow happens (D-43's beta bar: import → plate → slice → print), is only reachable sideways: through Create's *Import*, a file deep in Projects, or a Discover model page.
2. **Projects is a file browser.** Rows with a hammer icon and no picture ([projects](../reports/2026-12-12-navigation-audit/iphone-projects.png)); inside a project, raw folder names such as `slices/2026-12-12T1…0.20-vase_generic-pla` as section headers ([detail](../reports/2026-12-12-navigation-audit/iphone-project-detail.png)). It reads like Files, which is the "Desktop" feeling.
3. **The folder is asked for up front.** The welcome's fourth step, *Where projects live* (On this device · Choose a folder), and the empty Projects tab's *Choose Folder…* lead with storage before there is anything to store. "Workspace" also means two things: Alex's word for this folder, and the app's name for the plate editor.
4. **Three places hold "your things":** Projects, Discover's *Recent projects* and *Saved*, and Printer's files.
5. **Search is split:** a global tab that knows catalogue, projects and help; Projects' own search field; none on Discover or Printer.
6. **Create is loved and crowded:** five modes in one carousel, a describe bar that is not a text field, and every control on screen all the time.

## 2. Each tab's job, in one sentence (proposed)
- **Discover:** find something someone else made and print it.
- **Create:** make something new: from the camera, from words, or both.
- **Library** *(was Projects)*: everything you have, models first, each one a tap from the plate.
- **Printer:** what the printer is doing, and what it needs.
- **Search:** find anything in Thingforge, wherever it lives.

## 3. Tab bar options

| | Tabs | For | Against |
|---|---|---|---|
| **A. Same five, sharper jobs** *(recommended)* | Discover · Create · Library · Printer · Search | Least churn; matches D-33; every job above has a tab; Android's five destinations stay | Slicing still lives inside Library and Create, not a tab of its own: needs the *Plate* entry points below |
| **B. Slicing gets a tab** | Discover · Create · Plate · Printer · Search, Library inside Plate's sidebar | The core flow is one tap away; iPad's Workspace already has a navigator that could hold the library | The Workspace is a full-screen cover with its own chrome; as a tab it either loses the canvas space or hides the tab bar; two concepts in one tab |
| **C. Four tabs, Create as an action** | Discover · Library · Printer · Search, with a prominent **+ Create** (bottom accessory or toolbar) that opens the camera full screen | Camera gets the whole screen, like Camera opened from Photos; the immersive mode comes free | Create is Alex's favourite part, demoted to a button; one fewer destination on Android; `tabViewBottomAccessory` is meant for the current print |
| **D. Search inside screens only** | Discover · Create · Library · Printer, `.searchable` on each root | Fewer tabs; each search is precise | Loses "find anything"; help and cross-source results need a home; iOS 26+ expects the Search tab role for app-wide search |

**Recommendation: A**, with these changes:
- **Projects → Library**, a visual library (§4).
- **The plate gets front doors:** *New Plate* in Library's toolbar and in Create's *Import* menu; *Continue on the plate* for an unsaved plate as the first row of Library (and in the iPad sidebar under Library); *Slice* on every model and capture. The plate editor is called **the plate** in the UI ("Open on the plate"), so "Workspace" stops meaning two things.
- **Search both ways** (§6).

### Sketches

iPhone (compact):
```
┌─────────────────────────────┐   ┌─────────────────────────────┐
│ Library                ⚙ ⋯ │   │ ● Printing tower.gcode 42%  │ ← bottom accessory
│ ⌕ Search your library       │   │   31 min · 215° / 60°       │   (current print)
│ ┌───────┐┌───────┐┌───────┐ │   ├─────────────────────────────┤
│ │ plate │ │ vase  │ │ cube  │ │   │ Discover Create Library      │
│ │ (cont.)│ │ 3h12m │ │ STL   │ │   │ Printer               ⌕     │
│ └───────┘└───────┘└───────┘ │   └─────────────────────────────┘
│ Models · Prints · Captures  │
│ ┌──┐ Twisted Vase   ▸ Slice │
│ └──┘ 1 model · printed      │
│ ┌──┐ Desk Gear      ▸ Slice │
│ └──┘ 1 model                │
│ Folders: iCloud › Thingforge│
└─────────────────────────────┘
```

iPad (expanded and large), sidebar showing:
```
┌──────────────┬──────────────────────────────────────────────┐
│ ⌕ Search     │ Library            [New Plate] [Add Folder]  │
│ Discover     │ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ │
│ Create       │ │thumb │ │thumb │ │thumb │ │thumb │ │thumb │ │
│ Library      │ │Vase  │ │Gear  │ │Cube  │ │Hook  │ │Mars  │ │
│   Plate (1)  │ └──────┘ └──────┘ └──────┘ └──────┘ └──────┘ │
│   Models     │ Prints                                       │
│   Prints     │  tower.gcode  3h 12m · 12 g · Ender 3   ▸    │
│   Captures   │  bracket.gcode cancelled (sensor glitch) ▸   │
│   Folders    │                                              │
│ Printer      │                                              │
│   Ender 3 ●  │                                              │
│ ⚙ Settings   │                                              │
└──────────────┴──────────────────────────────────────────────┘
```
iPad starts with the top tab bar today; the sidebar with Library's sections and printers under Printer (already planned in `app-structure.md`) is what makes the iPad layout worth its width.

## 4. What Projects becomes: Library
- **Things, not folders.** The default view is a grid of models with thumbnails (Quick Look thumbnails already exist, [`files-and-ar.md`](../files-and-ar.md)), sorted by last touched. Filters: *Models · Prints · Captures*; group by project as an option. A project page leads with its model, then its prints (slice records as "Printed 3h 12m, 12 g, 0.20 mm, Ender 3"), then captures; raw folder names only under *Show in Files*.
- **Slicing and STL first:** every model has *Slice* (opens the plate), every print has *Print again* (preflight) and *Open on the plate*.
- **Discover's *Recent projects* and *Saved*:** Saved stays in Discover (it's catalogue bookmarks); *Recent projects* becomes "Continue" and opens Library.
- **Printer's files** stay in Printer (they're on the printer); a print in Library links to its file on the printer when it's there.

### The folder ("Workspace") becomes invisible
- **Nothing asks at first.** Remove *Where projects live* from the welcome. The first save goes to the app's iCloud folder (*iCloud Drive › Thingforge*), else *On My iPhone › Thingforge* (`ProjectStore`'s existing order, D-12), and says once: "Saved to iCloud Drive › Thingforge. Change in Settings › Storage."
- **Existing folders are an addition, not a choice:** *Add Folder…* in Library (and Settings › Storage) adds a folder like Alex's *3d Printing* as a source next to Thingforge's own, read as today (D-12's inference rules). That changes D-12's "one root" to "one save location plus any number of read folders": open question 3.
- **The empty Library** shows what it's for and two buttons: *Find a model* (Discover) and *Import a file*; *Add a folder you already have* is a link under them.

## 5. Create: a typing path and a full-screen camera
**What stays:** the camera first, overlays, the fused dimensions with sources (D-45).

**The split (recommended: one tab, two ways in):**
- **Typing:** the describe bar becomes a real text field over the camera, in every mode. Focusing it pauses and dims the camera and turns Create into the conversation (today's Describe chat, full height): the description, then the questions for the dimensions that matter, then *Make it* / *Save*. *Back to the camera* returns with everything kept. A setting, *Create starts with: Camera · Typing*, for people who never want the camera.
- **Camera:** the carousel keeps the camera modes. Proposed: **Measure · Hybrid · Scan**, Hybrid in the middle as the default. *Describe* leaves the carousel (it is the typing path); *Custom* becomes the *Type* button's sheet, which every mode already has.
- Alternative (open question 5): two entry points at the top of Create, *Camera* and *Type*, as a segmented control; or keep all five modes and only fix the bar.

**Full-screen camera (immersive):**
- A button (`arrow.up.left.and.arrow.down.right`) and a tap on an empty part of the camera hide the tab bar, navigation bar, status row, summary bar and mode picker (`.toolbarVisibility(.hidden, for: .tabBar, .navigationBar)`, `.statusBarHidden()`, `.persistentSystemOverlays(.hidden)`); only the shutter, the reticle while measuring, and live hints stay. Tap again to bring them back.
- Enters on its own while measuring two points or taking a series of scan photos, and leaves after the shot; the Camera Control button works in it (§7).
- Sketch (iPhone):
```
 normal                              full screen
┌─────────────────────────────┐    ┌─────────────────────────────┐
│ Create            ⚙ ☰ Save │    │                          ⤡  │
│ [AI Help] [More light]      │    │      [More light]           │
│                             │    │                             │
│          camera             │    │          camera             │
│            ⊕                │    │            ⊕                │
│ [ Describe the part…     ⌨ ]│    │                             │
│ [Measure | Hybrid | Scan]   │    │                             │
│  Import Measure ◯ Type      │    │             ◯               │
│ Discover Create Library …   │    │                             │
└─────────────────────────────┘    └─────────────────────────────┘
```
- iPad: the inspector column hides with the chrome; the camera takes the whole window.

## 6. Search: a tab and on every screen (recommended)
- **The Search tab stays** as "find anything": catalogue sources, Library (models, prints, captures), printer files and macros when a printer is connected, Settings pages, help. Results grouped by where they live (already how `SearchView` groups).
- **Each root gets its own scoped search** with `.searchable`: Discover (catalogue only, the same `FederatedSearch` without Library), Library (today's), Printer (files, macros, the log already has one). Each has a last row *Search everywhere for "…"* that switches to the Search tab with the query, so the two never compete.
- Create gets no search field; its "search" is the describe field, and Search's results can offer *Describe "…" in Create* when nothing matches.
- Spotlight and Shortcuts keep indexing projects and printers (`system-surfaces.md`); Library's models join them.

## 7. Camera and Apple frameworks: done, possible, worth doing
Checked against the iOS 27.2 SDK on this Mac and `CaptureKit` (`LiveCamera.swift`). iPhone 18 Pro specifics are not in the SDK; the rows assume the Pro line's triple camera, LiDAR and Camera Control.

| Capability | Today | Possible | Worth doing? |
|---|---|---|---|
| LiDAR scene depth | ARKit `sceneDepth` + `smoothedSceneDepth`, confidence map, measuring by unprojection | — | Done |
| High-resolution stills with ARKit | `captureHighResolutionFrame` | Pick `recommendedVideoFormatForHighResolutionFrameCapturing` / 4K format for sharper photos | **Yes**, small |
| Lens choice: ultra-wide, telephoto | Wide only (`builtInWideAngleCamera`, and ARKit's default) | AVFoundation `builtInTripleCamera` with automatic switching for photo-only modes; telephoto for small parts at a distance | **Yes** for Scan photos (Measure stays on ARKit) |
| Macro | None | The ultra-wide's close focus, via the virtual device's automatic switching | **Yes**: small parts (screws, clips) are the common case |
| Depth with stills | Photos carry no depth (AVFoundation path) | `builtInLiDARDepthCamera` + `isDepthDataDeliveryEnabled` puts LiDAR depth in each HEIC | **Yes**: gives scale to hand-taken photos, as Object Capture's images have |
| Focus and exposure | System auto | Tap to focus/expose (point of interest), lock focus during a scan series; iOS 27 `AVMetadataFocusTrackedObject` keeps a tracked object in focus | **Yes**, tap-to-focus first |
| Camera Control button | Not handled | `onCameraCaptureEvent` (shutter, and measuring point when measuring); `AVCaptureSystemZoomSlider` and custom `AVCaptureIndexPicker` for the mode on the button | **Yes**: the mode picker on the button is a natural fit |
| Launch from the Lock Screen / Camera Control | No | `LockedCameraCapture` extension: Create's camera from the Lock Screen and as the Camera Control app | **Maybe**: valuable, but an extension with its own limits (no project access until unlocked) |
| ProRAW | Imports DNG (re-encoded to HEIC) | Capture ProRAW for photogrammetry | **No** for now: Object Capture and `PhotogrammetrySession` want HEIC/JPEG; RAW costs memory and storage |
| Low light | Hint "More light" | iOS 27 low-light video noise reduction on the connection; ARKit `environmentTexturingEnabled` (iOS 27) | **Maybe**: try on device |
| Object Capture guidance | `ObjectCaptureView`, over-capture, Flip/Another pass | `ObjectCapturePointCloudView` to review coverage before building; no new Object Capture API in iOS 27.2 | **Yes**: the point cloud review before *Make a model* |
| Object tracking | No | iOS 27 ARKit `trackingObjects` with `.referenceobject`: track the real part once scanned, to overlay the printed model for a fit check | **Later**: the *check fit* idea in `files-and-ar.md` |
| Orientation | Photo orientation from the interface | iOS 27 `ARSession.viewRotationAngle` and `ARCamera.viewMatrix(viewRotationAngle:)` | **Yes**: it's the "photo orientation in every interface orientation" device check in `create.md` |
| Thermal and battery | Not watched | `AVCaptureSystemPressureState` (iOS 27 adds battery stress); depth module temperature | **Yes**: say "Phone is warm, depth may be less accurate" rather than silently worse numbers |
| Reading numbers | Typed | VisionKit `DataScannerViewController` / Vision text recognition to read a caliper's display or a label | **Maybe**: nice in Measure |
| Dictation | Keyboard microphone | `SpeechAnalyzer` for hands-free description while holding the part | **Later** |
| Foundation Models | Template suggestion (D-51) | Unchanged by this plan | — |
| Foldable (iPhone Duo in the simulator list) | Not checked | Layout by width already (D-25); Create's inspector beside the camera when open | Check with the app-resizability steps |

## 8. Why the describe field is "spotty" (diagnosis, not fixed)
Reproduced on both simulators ([Hybrid panel](../reports/2026-12-12-navigation-audit/iphone-hybrid-panel.png), [typing](../reports/2026-12-12-navigation-audit/iphone-hybrid-typing.png), [iPad typing](../reports/2026-12-12-navigation-audit/ipad-hybrid-typing.png)). Four causes, in order of how much they matter:

1. **The bar over the camera is not a text field, and it does a different thing per mode.** `ModeSummaryBar` (`App/Sources/Create/CreateModes.swift:207`) is a button styled like a field. In Describe it opens `DescribeChat`, which focuses its field (`CreateModes.swift:530`): typing works at once. In Hybrid it calls `openPanel()` (`CreateView.swift:244–248`, `266`), which opens the panel at the medium detent with the real field as the *second* section and **not focused** (`CaptureDetails.swift:22–26`; its `@FocusState` is only set by the starter chips). So one tap types in Describe and the same tap in Hybrid shows a list you then have to find the field in. In Measure, Scan and Custom the bar shows other text and there's no field at all.
2. **The rows above the field change while you type.** In Hybrid the mode section sits above the description (`CreateView.swift:86–87`). `ModeSection.hybrid` (`CreateModes.swift:333`) swaps its one-line hint for *Suggest a template* plus up to five prompt rows on the first character, and `CaptureSession.prompts` (`CaptureSession.swift:58`) re-derives those rows from the description on every keystroke. The field jumps about 170 pt down under your finger, the sheet grows to the large detent, and the rows keep reshuffling as words are recognised ("Width?" became "Hole diameter?" mid-sentence). On iPad the field moved from y 290 to 463 while typing.
3. **On iPad the keyboard lifts the camera controls.** The panel is an inspector column in the same window, so the keyboard's safe area applies to the camera overlays: the mode picker and capture bar jump up into the middle of the camera (y ≈ 1125 → 773) because the overlay `VStack` (`CreateView.swift:219–227`) doesn't ignore the keyboard safe area (only the camera layer ignores safe areas, `CreateView.swift:184`).
4. **On wider windows the bar disappears.** `showsSummary` (`CreateView.swift:242`) hides the bar whenever the panel shows on a regular-width window, so on iPad (panel open by default at expanded and large, `CreateView.swift:155–158`) there's no field over the camera; at medium width it comes and goes as the panel opens and closes.

Not reproduced: compact height (a phone on its side), where the bar sits in the leading column; to check with the fix.

**Fix direction (for when Alex says go):** one real `TextField` as the bar in every mode (focus in place, `axis: .vertical`, grows upward); `.ignoresSafeArea(.keyboard)` on the camera controls; the description first in the panel, prompts below it; prompts recomputed on submit or after a pause, not per keystroke; the bar stays on regular widths. This is the typing path of §5, so it should land with it.

## 9. Decisions that would change
- **forge D-33:** "Projects" → "Library"; Search's scope grows (printer files, settings) and each tab gets scoped search; *Recent projects* in Discover becomes *Continue*.
- **forge D-12:** a default save location without asking, plus any number of added read-only folders, instead of one chosen root.
- **forge D-45:** modes down to Measure · Hybrid · Scan; Describe becomes the typing path; Custom becomes the Type sheet; full-screen camera.
- **forge D-36:** no change in principle; the welcome loses the folder step, which makes it truer.
- **forge D-49:** the welcome's steps, the `tour.projects` tip and help page *Where projects live* reworded.
- **forge `docs/ui-design.md`, forge-ios `app-structure.md`, `create.md`, `ios-app.md`:** updated with whichever options land; Android's five destinations follow the same names (`platforms.md`).

## 10. Open questions for Alex
1. **Tab bar:** A (same five, Projects → Library, plate entry points) as recommended, or B (a Plate tab) or C (Create as a button)?
2. **Name:** *Library*, or keep *Projects*?
3. **Folders:** is "save to iCloud › Thingforge by default, add your *3d Printing* folder as a read source" right, or should new projects save *into* your folder once it's added?
4. **Search:** both a tab and scoped search on each tab, with *Search everywhere*?
5. **Create split:** one tab with the typing path behind the describe field (recommended), a *Camera · Type* switch at the top, or keep the five modes and only fix the field?
6. **Modes:** Measure · Hybrid · Scan, with Describe and Custom folded in?
7. **Camera work, first:** Camera Control, macro and lens switching, depth in photos, tap to focus, the point-cloud review. Which two first?
8. **The describe field fix:** land it alone now, or with the Create split?

## Steps, in order
| # | Step | Issue | State |
|---|---|---|---|
| 1 | Audit, screenshots, diagnosis, this plan | forge-ios#119 | done |
| 2 | Alex picks options (questions above); decisions updated in forge | forge-ios#119 | not started |
| 3 | Fix the describe field (§8) | to open | not started |
| 4 | Library: grid, filters, plate entry points; folder step out of the welcome | to open | not started |
| 5 | Search: scoped search per tab with *Search everywhere* | to open | not started |
| 6 | Create: typing path, modes, full-screen camera | to open | not started |
| 7 | Camera: the chosen items from §7 | to open | not started |

## How we'll know it's done
- Each tab's job sentence is on its root screen's empty state and in `app-structure.md`.
- From a fresh install, *slice an STL from Files* takes no setup step and at most three taps to the plate.
- In every Create mode, on iPhone and iPad, tapping the describe field puts the cursor in it, and typing moves nothing above it; snapshots at every layout class (D-25).
- First run with every welcome step skipped can still save a capture and slice it (D-36).

<!-- When it's finished: set **Status:** done (<date>), add the line below, move anything lasting into a decision or a kept-current doc, and move this file to docs/plans/done/ (git mv). Never delete a plan. -->
<!-- **Outcome:** <what landed, what didn't, where it lives now> -->
