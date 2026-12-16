# Plan: tabs and navigation, reworked ([h3ckman/forge-ios#119](https://github.com/h3ckman/forge-ios/issues/119))

**Status:** done (2026-12-16) · **Updated:** 2026-12-16

**Outcome:** Built in #152–#162: five tabs, Library, Search, and Create's two goals; mockup round 3 is the reference. What's left is forge's UI overhaul. What lasts: [`app/navigation.md`](../../app/navigation.md).

**Goal:** every tab has one job a person can say in a sentence; slicing and models have a clear home; nothing asks for setup before it's needed (D-36); Search finds anything and browses everything; Create keeps its camera, shows less at once, works without the camera for people who only type, and uses the iPhone's depth and lenses fully. App code changes only once Alex picks options; the describe field fix goes first, on its own (step 3).

Screenshots (demo mode and a fresh install, iPhone 18 Pro Max and iPad Air 13", iOS 27.2 simulators): [`reports/2026-12-12-navigation-audit/`](../../reports/2026-12-12-navigation-audit/). The brief for the mockup round is [`navigation-rework-mockups.md`](navigation-rework-mockups.md).

## Decided so far (Alex, 2026-12-12)
- **Projects becomes Library.**
- **Where projects are saved is the person's choice.** First launch saves to *On My iPhone › Thingforge* without asking; the note after the first save offers iCloud Drive with one tap (iCloud by default would break the promise that nothing leaves the device unless the person chooses, and fill free iCloud plans with captures); adding a folder of your own offers to save there; it's always visible and changeable (§4, D-12 rev 6).
- **Search keeps its own tab**, and may grow into browsing (§6). It sits **inside the tab bar** like the other tabs, not apart from it (Alex, after mockups round 1).
- **The describe field is fixed first, on its own** so it can be rolled back, then Create is reworked as a whole (§5, §8).
- **Create has two goals, Part · Scan** (Alex, after mockups round 2). A separate *Measure* goal adds little: LiDAR's ±5 mm can't settle small parts, Part's *Measure* already works before anything is described, and checking fit belongs later, on a printed part in Library.
- **The fifth tab is called Search**, with Browse before typing, as in Apple's own apps; *Browse* would blur into Discover.
- **The tab bar stays visible on Create's camera page**, and the current-print bar hides there (four rows instead of five). The system minimises a tab bar only on scroll and has no gesture to bring a hidden one back, so hiding it is left to full screen, which the person chooses and undoes with a tap.
- **Round 3 is the last round of mockups for now;** after it, the redesign is built (steps 4–7).
- **Camera:** Camera Control, macro and the ultra-wide, LiDAR depth kept and shown, and tap to focus are wanted; the point-cloud review is worth building out (§7).

## 1. What's there today
Tabs: **Discover · Create · Projects · Printer**, plus **Search** (`Tab(role: .search)`); Settings from a gear on every tab's root (`RootView.swift`). Sidebar-adaptable `TabView`: a floating tab bar on iPhone, the iPadOS top tab bar on iPad (the sidebar is one tap away, and holds only the five tabs).

| Tab | What it does now | How people get there | Overlaps |
|---|---|---|---|
| **Discover** | Catalogue home: story cards, NASA Featured, Simple shapes, Recent projects, Saved, categories; model pages with fit, licence, *Open in Workspace*, *Add to Projects* | First tab | *Recent projects* and *Saved* are a second Projects; no search field of its own |
| **Create** | Live camera, five modes (Measure · Scan · Describe · Hybrid · Custom), AI chip, panel with description, dimensions, photos, Save; *Import* and *Start with a test cube* open the plate | Second tab | *Import* is a Library/slicing job; Describe and Hybrid both show a describe bar that does different things |
| **Projects** | The projects folder as groups, projects, Unsorted; a project is a file list; tap a model → the plate | Third tab; share sheet's "Show Projects" | Its own `.searchable` *and* the Search tab; Printer also lists G-code |
| **Printer** | Status, health and doctor, temperatures, controls, files, send G-code, preflight | Fourth tab; Live Activity | G-code files overlap Projects |
| **Search** | Help topics before a query; then catalogue sources, projects and help, grouped by source | Search tab | Projects' search; no printer files, captures or settings |
| *(the plate, "Workspace")* | Prepare, Slice, Preview, Print/Export. A full-screen cover | Create › Import, a model in a project, Discover's *Open in Workspace*, Shortcuts | **No tab or button says "slice"** |
| *(Settings)* | AI, tips and help, demo mode, developer, licences | Gear on each tab | — |

**What the audit found**
1. **Slicing has no front door.** The plate, where the beta's core flow happens (import → plate → slice → print), is only reachable sideways. Closing it discards the plate without asking.
2. **Projects is a file browser:** hammer icons, no pictures, raw folder names like `slices/2026-12-12T1…0.20-vase_generic-pla` as headers.
3. **Storage is asked about first.** The welcome's *Where projects live* step defaults to *On this device* (not iCloud) and says "Change it later from the Projects tab"; a fresh Projects tab is an empty state whose only button is *Choose Folder…*. "Workspace" also means two things.
4. **Three places hold your things:** Projects, Discover's *Recent projects* and *Saved*, and Printer's files.
5. **Search is split:** a global tab, plus a field in Projects only.
6. **Create shows everything at once:** status row, AI chip, summary bar, five-way mode picker, capture bar, and the tab bar, all over the camera; camera permission is asked the moment the tab opens, even for someone who only wants to type.
7. **The app's tint is system blue**; the brand's accent is ember orange (forge `design/brand/color-roles.md` proposes ember as the tint; the welcome already uses it). The mockups should settle it.

## 2. Each tab's job, in one sentence
- **Discover:** find something someone else made and print it.
- **Create:** make something new: from the camera, from words, or both.
- **Library:** everything you have, models first, each one a tap from the plate.
- **Printer:** what the printer is doing, and what it needs.
- **Search:** find anything in Thingforge, or browse it.

## 3. Tab bar
| | Tabs | For | Against |
|---|---|---|---|
| **A. Same five, sharper jobs** *(recommended)* | Discover · Create · Library · Printer · Search | Least churn; matches D-33; Android's five destinations stay | Slicing lives inside Library and Create, so it needs the entry points below |
| B. Slicing gets a tab | Discover · Create · Plate · Printer · Search | The core flow is one tap away | The plate is a full-screen canvas; as a tab it loses space or hides the tab bar |
| C. Four tabs, Create as an action | Discover · Library · Printer · Search, **+ Create** opens the camera full screen | Camera gets the whole screen | Demotes Create, Alex's favourite part |

**Recommendation: A**, with the plate's front doors: *New Plate* in Library's toolbar and Create's Import menu; *Continue on the plate* as Library's first row when a plate is open or was closed unsaved; *Slice* on every model and capture. In the UI the editor is **the plate** ("Open on the plate"), so "Workspace" stops meaning two things. Closing a plate with changes asks *Keep this plate?* (Keep · Discard), and a kept plate shows under *Continue*.

## 4. Library, and where things are saved
**Library's layout (to mock up):** a grid of things with thumbnails (Quick Look thumbnails exist, [`files-and-ar.md`](../../app/files-and-ar.md)), sorted by last touched; a segmented filter *All · Models · Prints · Captures*; group by project as a view option. A project page leads with its model and a big *Slice* button, then *Prints* (slice records in words: "3 h 12 m · 12 g · 0.20 mm · Ender 3", with *Print again*), then *Captures*; folder names only under *Show in Files*. Discover's *Recent projects* becomes *Continue* and opens Library; *Saved* stays in Discover (catalogue bookmarks).

**Saving, transparent and the person's choice (Alex's answer):**
- **First launch asks nothing.** New projects go to *On My iPhone › Thingforge*; the welcome loses its *Where projects live* step. The note after the first save offers *iCloud Drive* in one tap (decided 2026-12-12, D-12 rev 6).
- **Always visible, in three places** (to mock up; the first is the main one):
  1. **Library's title menu** (the system's `toolbarTitleMenu`, as Files and Notes use): tapping *Library ▾* shows *Save new projects to:* with a checkmark on the current folder, every added folder, *Add a Folder…*, and *Show in Files*.
  2. **Every save says where.** Create's Save, Discover's *Add to Library* and the share extension show a *Save to: Thingforge ▾* row, and the first save shows a one-time note: "Saved to iCloud Drive › Thingforge. Change where new projects go from Library's title."
  3. **Settings › Storage:** the same list, with how much space captures use.
- **Adding your own folder** (*Add a Folder…*, or the empty Library's *Use a folder you already have*): after the picker, one question: *Save new projects in "3d Printing"?* → **Save Here** (it becomes the save location: Alex's expectation) or **Only Show Its Projects** (read, like today). Either way its projects appear in Library, badged with their folder when there's more than one.
- **Several folders:** Library shows everything from every folder; the title menu and a *Folders* section at the bottom (iPad: in the sidebar under Library) list them. One is the save location at a time.
- Avoid the words "workspace" and "working directory": *Save new projects to* says what it does.

Sketch, iPhone:
```
┌─────────────────────────────┐      ┌─────────────────────────────┐
│        Library ▾       ⚙  ＋ │      │ Save new projects to        │
│ ⌕ Search your library        │      │ ✓ Thingforge   iCloud Drive │
│ [All|Models|Prints|Captures] │      │   3d Printing  iCloud Drive │
│ Continue                     │      │ ─────────────────────────── │
│ ┌──────┐ plate, 2 objects    │      │   Add a Folder…             │
│ └──────┘ unsaved · 5 min ago │      │   Show in Files             │
│ ┌────┐┌────┐┌────┐           │      └─────────────────────────────┘
│ │vase││gear││cube│           │        ↑ tapping "Library ▾"
│ └────┘└────┘└────┘           │
│ Folders: Thingforge ·        │
│          3d Printing         │
└─────────────────────────────┘
```

## 5. Create: less at once, a typing page, two goals
**Why the modes overlap.** Measure, Describe, Custom and most of Hybrid all end in the same thing: **a part made to fit**, built from a template and its dimensions. They differ only in which inputs they lead with (LiDAR points, words, typed numbers). Only **Scan** ends somewhere else: **a copy of an object's shape**, a mesh from photos, sized by a measurement. Five modes describe inputs; the person thinks in outcomes.

**Proposal: two goals, inputs as tools.**
| Goal | Ends in | Inputs, all optional | Camera engine |
|---|---|---|---|
| **Part** (default) | a part made to fit: a template with dimensions, then the plate | description (words or voice), LiDAR measurements, typed numbers, reference photos, AI help | ARKit (depth, measuring, the depth overlay) |
| **Scan** | a copy of the shape: a mesh, repaired, sized, then the plate | photos (with depth), the guided walk-around, one measurement for size | AVFoundation for photos (macro, lenses, Camera Control); Object Capture for the walk-around |

Today's modes map onto these: Measure, Describe, Custom and Hybrid → **Part** (Hybrid's "everything at once" becomes how Part simply works); Scan → **Scan**. The AI level moves from per mode to per capture (one *AI Off · Help · Lead* in the panel). Decided: two goals (a third, *Measure*, was weighed and dropped; see *Decided so far*).

**The camera or not (for people who only type).**
- Create opens to **the typing page** until the camera is first used, so camera permission is asked only when someone chooses the camera (D-36). After that it opens the way it was last left. *Changed after building (Alex, 2026-12-12, [#175](https://github.com/h3ckman/forge-ios/issues/175)):* Create opens on the camera; the capture bar keeps *Import*, *Measure* in both goals and *Questions* in Part, two tools each side of the shutter; Part · Scan is the glass segmented capsule the modes had, not plain text.
- **The typing page** is a normal page (system background, no camera): a large *What do you want to make?* field with starter chips; once there's a description, the dimensions that matter appear below as rows to fill (*Hole diameter · mm*), with *Suggest values* (AI) and the photos and measurements already taken; at the bottom *Make it* and *Save*. A **camera button** in the toolbar switches to the camera, keeping everything.
- **The camera page** has a **keyboard button** that switches back. Typing into the describe field on the camera page doesn't switch pages; the field just works in place.

**What the camera page shows, by state** (less at once):
| State | On screen |
|---|---|
| Aiming (default) | Top: *Done/Save* only when there's something to save, and the depth readout ("42 cm"). Bottom: the **describe field** (a real text field), the goal switcher as plain text like the Camera app (*PART · SCAN*), and a three-button bar: tool · shutter · tool. Tab bar visible |
| Something to say | One hint pill at a time ("More light"), replacing the depth readout |
| Measuring | Only the reticle, the instruction ("Now the other end"), the **+** shutter and *Done*. The rest fades |
| Typing in the field | Camera dims; the field rises with the keyboard; the dimension prompts show as chips above it; nothing else moves |
| Full screen | Button or a tap on empty camera: tab bar, navigation bar, status bar and the field hide; shutter, reticle and live hints stay. Tap again to restore |

The capture bar per goal: **Part**: *Measure* · shutter (photo, or + while measuring) · *Type a number*. **Scan**: *Photos* (library import) · shutter · *Walk around*. *Import a model* moves to the toolbar's ＋ menu with *New Plate* and *Test cube*. The AI chip leaves the camera; AI shows where it acts (a *Suggest values* button, the AI marks on values).

Sketches (iPhone):
```
 Typing page                      Camera, Part, aiming             Camera, measuring
┌─────────────────────────────┐ ┌─────────────────────────────┐ ┌─────────────────────────────┐
│ Create            📷  Save  │ │ Create         ⌨  ⤢  Save  │ │                       Done  │
│                             │ │                     42 cm   │ │   Now the other end         │
│ What do you want to make?   │ │                             │ │                             │
│ ┌─────────────────────────┐ │ │   ┌───────────────────┐     │ │         camera              │
│ │ hook for a 20 mm rail   │ │ │   │  ░░ depth mesh ░░ │     │ │     •────────⊕              │
│ └─────────────────────────┘ │ │   │  ░ object box  ░  │     │ │      38.5 mm ±6             │
│ Hook · Box · Bracket · …    │ │   │  ≈ 64×22×40 mm    │     │ │                             │
│ Dimensions that matter      │ │   └───────────────────┘     │ │                             │
│  Rail diameter      20 mm ✓ │ │ [hole diameter?][depth?]    │ │                             │
│  Hook depth          — mm   │ │ [ Describe the part…     ] │ │                             │
│  Wall thickness      — mm   │ │        PART · SCAN          │ │                             │
│ [✦ Suggest values]          │ │  Measure    ◯    Type       │ │             ⊕               │
│ [Make it]   [Save]          │ │ Discover Create Library …   │ │                             │
└─────────────────────────────┘ └─────────────────────────────┘ └─────────────────────────────┘
```
iPad: the typing page is a two-column form (description and chips left, dimensions right). The camera page keeps the panel as an inspector column (open by default on wide windows); the describe field stays over the camera at every width.

## 6. Search, and browsing
**Recommendation: keep the system Search tab and make its empty state a Browse page,** as Apple Music, Podcasts and the App Store do: before you type, it's a directory; when you type, results grouped by where they live.
- **Browse, before typing:** tiles for **categories** (from forge `catalog/categories.json`), then **sources** (Featured, Thingforge Originals, MyMiniFactory, Thingiverse, each with its sign-in state), **your library** (Models, Prints, Captures, Folders), **the printer** (Files, Macros, History, when one is set up), and **help topics** as a list. Tiles on iPhone in two columns; on iPad a grid, or the sidebar can list the same sections.
- **Results:** one list grouped by source, as `SearchView` does now, plus printer files, captures and Settings pages.
- **Inside the tab bar, not apart (Alex, 2026-12-12).** `Tab(role: .search)` is drawn by iOS 26/27 on iPhone as a separate circle at the end of the bar, which Alex finds disjointed. So Search becomes an ordinary fifth `Tab` named *Search* (magnifier), whose page keeps its field at the top (`.searchable(placement: .navigationBarDrawer(displayMode: .always))`) over the Browse content.
  - *Gives up:* the system's search placement, and on iPhone the field that morphs out of the tab bar.
  - *Gains:* five equal destinations, as Android's navigation suite has them (D-29), and the same row in the iPad sidebar as every other tab.
  - *To check when built:* the bar at five equal tabs with the largest text sizes, and that the tab bar's search role isn't needed elsewhere (it isn't today).
- **Each tab's own search stays scoped** (Library's, Printer's files, the log's) and ends with *Search everywhere for "…"*. Discover gets none: the Search tab is its search.
- **Category browsing lives in Search's Browse page** (category chips or tiles at the top, before anything is typed). Discover keeps one *Browse* row or button that opens it, instead of its own category section. Agreed with the external-catalogues session, which owns the data side (one shared model format, a JSON Schema in forge `spec/`).

## 6a. Discover and the model page (Alex's notes, via the external-catalogues session, 2026-12-12)
MyMiniFactory and Thingiverse sign-in, per-site search groups and the full model page from each site are live (forge-ios PR #121). Alex's notes on what's next:
- **The model page puts actions first.** Today *Open in Workspace* and *Add to Projects* sit below a long description. New order: a picture gallery → title, creator and source → the actions (**Open on the Plate**, **Add to Library**, *Open on MyMiniFactory/Thingiverse*) → a compact licence summary → the description, collapsed to a few lines with *More* → files → links. Descriptions get real formatting: Thingiverse sends Markdown, MyMiniFactory sends HTML whose paragraph breaks are lost today. On regular widths, the gallery on the left and the details on the right.
- **Discover's order is varied, not all NASA.** A hero carousel mixing sources; then short rows (Featured, Thingforge Originals, one row per signed-in site, newest or popular), each about six items with *See All*; the NASA shelf lower down.
- **Other sites are one tap away.** When no site is signed in, a dismissible card on Discover and in Search's Browse page: "See models from MyMiniFactory and Thingiverse" → *Sign In*, opening Settings › Discover › Sources. Shown through the guidance (TipKit) layer, once, and brought back from Settings.
- **Models without a picture:** when the model page opens, render the first small printable file (under about 5 MB) on the device and cache only the image, never the file; otherwise the site's own render, else a placeholder. Never for list cells, since it means a download.
- **Small fixes noted there:** the system sign-in sheet calls the app "Forge" (`CFBundleDisplayName` should say Thingforge); the catalogue cache keeps old listings across app updates. They belong to the catalogue work, not this plan.

## 7. Camera and depth: what to build
Checked against the iOS 27.2 SDK on this Mac, `CaptureKit/LiveCamera.swift`, Apple's documentation and the apps named (research, 2026-12-12). **The constraint that shapes everything:** three camera engines, only one at a time. ARKit gives depth, measuring and the scene mesh, but no macro, no lens choice and no Camera Control sliders. AVFoundation gives macro, lenses, Camera Control sliders and depth inside photos, but no mesh. Object Capture runs its own camera with its own guidance. Thingforge already has the first two (`LiveCamera.Backend`); the goal decides which runs (Part → ARKit, Scan photos → AVFoundation, Walk around → Object Capture), so people never pick an engine.

**What's done today:** LiDAR depth drives measuring (two points unprojected from the depth map) and the "42 cm" readout; Object Capture's own images carry depth. **What's missing:** photos taken in Create keep no depth, nothing shows the depth on screen, only the wide lens is used, there's no tap to focus, and the hardware button does nothing.

### 7.1 Depth you can see, and the object in focus (Alex: "we need this")
- **Live depth mesh:** turn on ARKit's scene reconstruction (`sceneReconstruction = .mesh`, LiDAR devices) and draw the mesh as a faint wireframe over the camera that fills in as surfaces are seen, the way Polycam and Scaniverse show "scanned". Apple notes the mesh refines over time rather than in real time, so it reads as "coverage", not exact shape.
- **The object in focus:** each frame, Vision's subject mask (`VNGenerateForegroundInstanceMaskRequest`, iOS 17, no LiDAR needed) finds the prominent object; LiDAR depth inside the mask gives its 3D extent. Draw an outline around it and a box with a live size: "≈ 64 × 22 × 40 mm · LiDAR ±8". Tap another object to switch. Object Capture shows the same idea (an automatic box you can adjust) during its detecting step.
- **The box feeds the dimensions:** *Use these sizes* adds width, depth and height as LiDAR readings with their tolerance (D-45's fused dimensions), ranked below anything measured by hand.
- **Depth saved with every photo:** in Scan's photo mode, AVFoundation's `builtInLiDARDepthCamera` with depth delivery puts the depth map inside each HEIC, as Object Capture's images have, so hand-taken photos carry real scale. In Part, each still saves the current depth map and camera intrinsics beside the photo (whether `captureHighResolutionFrame` carries depth isn't documented: a device check).
- **Device checks:** the subject mask's speed per frame on A17 Pro / M1; mesh plus mask plus measuring together (thermal: watch `AVCaptureSystemPressureState`, which iOS 27 extends with battery stress, and say "the phone is warm, depth may be less accurate" instead of quietly giving worse numbers).

### 7.2 Camera Control: what it buys
- **Click = the shutter**, or *add a measuring point* while measuring (`onCameraCaptureEvent`; the volume buttons do the same). The app decides what the click does. Events arrive only while the app is actively using the camera; whether ARKit's session counts is a device check.
- **Slide = a control the app defines**, in AVFoundation mode only (controls attach to an `AVCaptureSession`, which ARKit doesn't expose): in Scan's photo mode, the system zoom slider and a custom picker for *Macro · 1× · 2× · 5×*, or the goal (*Part · Scan*).
- **Launch Create from Camera Control or the Lock Screen** needs a `LockedCameraCapture` extension: later, with its own limits (no access to the library until unlocked).

### 7.3 Macro and the ultra-wide
AVFoundation only: a virtual camera (`builtInTripleCamera`, or `builtInDualWideCamera`) switches to the ultra-wide for close focus automatically, which is how Camera's macro works; `minimumFocusDistance` says how close. ARKit always uses the wide camera for the image, so **macro means Scan's photo mode**, not measuring. Show a small *Macro* badge when it engages, like Camera does. Small parts (clips, knobs, screws) are the common case, so this comes first among the lens work.

### 7.4 Tap to focus
AVFoundation: focus and exposure points of interest, with a lock for a scan series. ARKit: through `configurableCaptureDeviceForPrimaryCamera` (iOS 16), which Apple says can trigger focus events: a device check, and Apple warns big changes hurt tracking. The rule for taps: while measuring, a tap places a point; otherwise a tap focuses and picks the object in focus (§7.1).

### 7.5 The review before building ("point cloud")
**What it is:** after a walk-around, before spending minutes building a model, show what was captured in 3D so gaps are obvious. Apple's `ObjectCapturePointCloudView` shows the captured points as a 3D cloud you can spin; Apple's own flow shows it between passes ("flip the object and do another pass?"). RealityScan colours its live point cloud by coverage, red to green; KIRI shows a point-cloud minimap of what still needs passes.
**What it buys:** fewer failed or holey models. Today *Make a model* is the first time you find out the bottom is missing, minutes later.
**Thingforge's version:** one **Review** screen before *Make a model*, for every scan:
- the 3D point cloud (walk-arounds) or the cameras placed around the object (photo scans, from the existing poses pass, `PhotoCoverage`);
- the coverage ring already built (eight sides plus the top), with the thinnest sides as prompts ("3 more from the back");
- the object box and its LiDAR size from §7.1, so scale is checked before building;
- three buttons: **Make a model** · **Another pass** (or *Flip it*) · **Add photos**.
It ties the live depth (§7.1) to the end of the scan: the same box and coverage the person saw while scanning, now as a checklist.

### 7.6 Also worth doing (from the gap list)
| Item | Why | When |
|---|---|---|
| High-resolution ARKit stills (`recommendedVideoFormatForHighResolutionFrameCapturing`) | sharper reference photos in Part | with 7.1 |
| `ARSession.viewRotationAngle` (iOS 27) | photos upright in every orientation (an open device check in `create.md`) | with 7.1 |
| Low-light noise reduction (iOS 27), ARKit environment texturing (iOS 27) | dim workshops | try on device |
| Read a caliper's display (Vision text recognition) | typed values without typing | later |
| `SpeechAnalyzer` dictation | describe while holding the part | later |
| ARKit object tracking with `.referenceobject` (iOS 27) | overlay the printed model on the real part to check fit | later, with *check fit* |
| ProRAW | Object Capture and `PhotogrammetrySession` want HEIC/JPEG; RAW costs memory | no |

## 8. The describe field: why it's spotty, fixed first
Reproduced on both simulators ([Hybrid panel](../../reports/2026-12-12-navigation-audit/iphone-hybrid-panel.png), [typing](../../reports/2026-12-12-navigation-audit/iphone-hybrid-typing.png), [iPad typing](../../reports/2026-12-12-navigation-audit/ipad-hybrid-typing.png)). Five causes:
1. **The bar over the camera is a button, not a field, and does something different per mode.** `ModeSummaryBar` (`CreateModes.swift:207`): in Describe it opens `DescribeChat`, which focuses its field (`CreateModes.swift:530`); in Hybrid it calls `openPanel()` (`CreateView.swift:244–248`, `266`), where the real field is the *second* section and isn't focused (`CaptureDetails.swift:22–26`). In Measure, Scan and Custom there's no field at all.
2. **The rows above the field change while you type.** The mode section sits above the description (`CreateView.swift:86–87`); `ModeSection.hybrid` (`CreateModes.swift:333`) swaps a one-line hint for *Suggest a template* and up to five prompts on the first character, and `CaptureSession.prompts` (`CaptureSession.swift:58`) recomputes them on every keystroke. The field jumps about 170 pt, the sheet grows to large, and rows reshuffle mid-sentence ("Width?" became "Hole diameter?").
3. **On iPad the keyboard lifts the camera controls** into the middle of the camera (y ≈ 1125 → 773 pt): the overlay `VStack` (`CreateView.swift:219–227`) doesn't ignore the keyboard safe area.
4. **On wider windows the bar disappears** whenever the panel shows (`showsSummary`, `CreateView.swift:242`).
5. **After the panel is swiped away, the bar stops opening it.** On iPhone, dismissing the panel sheet by dragging left `showsDetails` true: tapping the bar (`openPanel()` sets it true again) did nothing, and the toolbar's Details button needed two taps (the first set it false). Taps during the sheet's dismissal animation were also lost.

Not reproduced: compact height (a phone on its side).

**The fix, on its own PR (step 3), before the Create rework:** one real `TextField` as the bar in every mode, focused in place; Describe's chat stays as the "questions" flow behind a button; `.ignoresSafeArea(.keyboard)` on the camera controls; the description first in the panel and prompts below it; prompts recomputed on submit or after a pause; the bar kept on regular widths; `showsDetails` reset when the sheet is dismissed (an `onDismiss`-style write-back, or a separate sheet on compact widths instead of the inspector's adaptive sheet). Snapshot tests for each mode at every layout class.

## 9. Decisions that would change
- **forge D-33:** Projects → Library; Search's Browse page and wider scope; Discover's categories move to Search; *Recent projects* → *Continue*; Discover's order and the model page's layout (§6a); *Open in Workspace* → *Open on the Plate*, *Add to Projects* → *Add to Library*.
- **forge D-12:** a default save location without asking, any number of added folders, the person choosing which one new projects go to.
- **forge D-45:** five modes → two goals (Part · Scan) with optional inputs; a typing page; the depth overlay and object box; the review before building; AI level per capture.
- **forge D-36:** unchanged; the welcome loses the folder step and Create stops asking for the camera before it's used.
- **forge D-49:** the welcome's steps, `tour.projects` and help page *Where projects live* reworded.
- **forge D-26 (device floor):** the depth overlay's cost on A17 Pro / M1, after the device check.
- Docs: forge `docs/ui-design.md`; here `app/navigation.md`, `create.md`, `app/overview.md`, `discover.md`; Android's five destinations follow the names.

## 10. Open questions for Alex
Settled: the tab bar (A, with Library and the plate's entry points), Search inside the bar, two goals, the tab bar on the camera page. Taken as the default in the round-2 mockups and to confirm while building: saving from Library's title menu and on every save; the typing page first until the camera is used; ember as the tint; the mesh and the object box together, the mesh light on the part.

## Steps, in order
The build is planned in [`navigation-build.md`](navigation-build.md) (steps 4–7 below, split into Library, Tab bar and Search, Create, Discover, and the camera work).

| # | Step | Issue | State |
|---|---|---|---|
| 1 | Audit, screenshots, diagnosis, this plan | forge-ios#119 | done |
| 2 | Mockups of the flows in [`navigation-rework-mockups.md`](navigation-rework-mockups.md): round 1 (Flows 5, 10, 2) reviewed in [`reports/2026-12-12-mockups-round-1.md`](../../reports/2026-12-12-mockups-round-1.md), round 2 (every flow) in [`reports/2026-12-12-mockups-round-2.md`](../../reports/2026-12-12-mockups-round-2.md); Alex picks; decisions updated in forge | forge-ios#119 | in progress |
| 2a | Mockups kept as HTML in the repo: [`mockups-in-repo.md`](mockups-in-repo.md) | forge-ios#129 | in progress (rounds 1 and 2 imported) |
| 2b | Mockups round 3, **the last round for now**: the asks in [`reports/2026-12-12-mockups-round-2.md`](../../reports/2026-12-12-mockups-round-2.md) | forge-ios#119 | asked for |
| 3 (done first) | The describe field fix | forge-ios#122, PR [#126](https://github.com/h3ckman/forge-ios/pull/126) | in review |
| 4 | Library: grid, filters, plate entry points, saving (§4); folder step out of the welcome | to open | not started |
| 5 | Search: Browse page, wider results, scoped search with *Search everywhere* (§6), with the catalogue session | to open | not started |
| 5a | Discover's order, the sign-in card, and the model page (§6a), with the catalogue session | to open | not started |
| 6 | Create: goals, typing page, states, full screen (§5) | to open | not started |
| 7a | A shorter first launch: one welcome screen, choices asked where they're needed (Flow 8): [`done/first-launch.md`](first-launch.md) | forge-ios#196 | done |
| 7 | Camera: depth overlay and object box, depth in photos, macro and lenses, Camera Control, tap to focus, the review (§7); its own plan when it starts | to open | not started |

## How we'll know it's done
- Each tab's job sentence is on its root screen's empty state and in `app/navigation.md`.
- From a fresh install, *slice an STL from Files* takes no setup step and at most three taps to the plate.
- In every Create state, on iPhone and iPad, tapping the describe field puts the cursor in it and typing moves nothing above it; snapshots at every layout class (D-25).
- First run with every welcome step skipped can save a capture and slice it, and the save says where it went (D-36).
- With the camera on a LiDAR device, the object in front is outlined with a size, and photos saved from Scan carry depth.

<!-- When it's finished: set **Status:** done (<date>), add the line below, move anything lasting into a decision or a kept-current doc, and move this file to docs/plans/done/ (git mv). Never delete a plan. -->
<!-- **Outcome:** <what landed, what didn't, where it lives now> -->
