# Plan: building the navigation rework ([h3ckman/forge-ios#119](https://github.com/h3ckman/forge-ios/issues/119))

**Status:** Draft, for Alex: two pieces to start now, the rest after mockups round 3 (started 2026-12-12) · **Updated:** 2026-12-12

**Goal:** the app matches the decided design (forge D-33 update, D-12 rev 6, D-45 update; forge [#98](https://github.com/h3ckman/forge/pull/98)) and the mockups in [`mockups/navigation-rework/`](../mockups/navigation-rework/README.md): Library in place of Projects, Search as an ordinary fifth tab with Browse, the plate's front doors; then, after round 3, Create and Discover's model page; the camera work under its own plan. The design and the reasons are in [`navigation-rework.md`](navigation-rework.md); this plan is how the code gets there.

## What starts now, and what waits
| Piece | Starts | Why |
|---|---|---|
| **A. Library** (storage, grid, project page, the plate's front doors, the welcome without the folder step) | now | Round 3 only moves the print bar off Library's content |
| **B. Tab bar and Search** (five equal tabs, Search with Browse, the current-print bar, the iPad sidebar) | now | Round 3 only drops an alternative and fixes the minimised bar |
| C. Create: two goals, the typing page, the camera page | after round 3 | Round 3 redraws the camera page's controls |
| D. Discover: the home's order, the sign-in card, the model page | after round 3 | Round 3 adjusts the print bar on these screens; the catalogue work is still moving |
| E. Camera and depth (§7 of the rework plan) | its own plan, when C is done | Needs device checks on LiDAR, macro, Camera Control |

A and B run as **two sessions in parallel**, each in its own worktree, with its own issue and PR.

## Before they start
1. **Merge** draft PR [#120](https://github.com/h3ckman/forge-ios/pull/120) (the plans, the mockups, the tools) and forge [#98](https://github.com/h3ckman/forge/pull/98) (the decisions), so both sessions start from main with the mockups and decisions in place. [#126](https://github.com/h3ckman/forge-ios/pull/126) (the describe field) can merge any time; neither session touches Create.
2. **Decide the iCloud question** (open question 1): saving to *iCloud Drive › Thingforge* by default needs the app's iCloud container turned on. The project defines `iCloud.app.thingforge` but leaves the capability off (`docs/guides/testflight.md`), and turning it on needs Alex's Apple developer account.

## Who owns which files
Keeping the two sessions apart:
- **A owns** `App/Sources/Projects/` (all of it), `Packages/ProjectStore/`, `Packages/ProjectFormat/` (only if the library model needs a field), the plate's close in `App/Sources/Workspace/WorkspaceView.swift` and `OpenWorkspace.swift`, the saves' "Save to" row and first-save note in Create's `save()` and the share extension, Discover's *Add to Projects* label in `CatalogItemView.swift`, and forge's `design/app-guides/` changes (welcome, `tour.projects`, `help/projects-folder.md`).
- **B owns** `App/Sources/RootView.swift`, `App/Sources/System/AppRouter.swift`, `App/Sources/Discover/SearchView.swift` (and any new Search files), the current-print bar (new, in `App/Sources/System/`), and the iPad sidebar.
- **Shared, on purpose small:** B adds `AppRouter.searchQuery` (switches to Search with a query) and `AppRouter.libraryFilter` (opens Library on *Models*, *Prints*, *Captures* or a folder); A reads `libraryFilter` and calls `searchQuery` from Library's *Search everywhere* row. Whichever lands second rebases on the first; the conflict is a couple of lines in `AppRouter.swift`.
- **Names in code stay** (`ProjectsView`, `ProjectsStore`, `RootView.Section.projects`) so the two branches don't fight over renames; only words people see change. A rename of the types can follow as its own small PR.

## A. Library
Mockups: round 2, Flow 2 (2.1–2.7), Flow 7 (7.1, 7.2, 7.5–7.7), Flow 8 (8.1–8.5); notes under each frame in `round-2/index.html`.

**Storage (D-12 rev 6)**
- `ProjectsStore` goes from one location to **several folders plus one save location**: the app's own folder (iCloud container when on, else *On My iPhone › Thingforge*) is always there; added folders are bookmarks kept as a list (`ProjectLocationBookmark` grows into a small list store); one of them is marked as where new projects save. An existing single bookmark from before becomes an added folder that is the save location (rev 6's migration rule).
- Library reads every folder (the existing scanner, per folder) and merges the results, each project knowing its folder.
- Every writer (`CaptureSession.save`, Make a model's save, Discover's *Add to Library*, `SharedImports` from the share extension) asks the store for the save location instead of resolving the bookmark itself (today `CreateView.save()` does that).
- If the iCloud container is on: `FileManager.url(forUbiquityContainerIdentifier:)` resolved off the main thread, `Documents/` inside it, `NSMetadataQuery` for changes there (CLAUDE.md's project conventions).

**Library's screen**
- The title menu (`toolbarTitleMenu`): *Save new projects to* with a checkmark, each folder (name and where it is), *Add a Folder…*, *Show in Files*.
- *Add a Folder…* through the existing folder picker, then one question: **Save Here** / **Only Show Its Projects**.
- Toolbar: Settings, a sort and view menu (*Last Touched · Name · Date Added*; *Grid · List*; *Group by Project*), and ＋ (*New Plate · Import a File · Add a Folder…*).
- `.searchable` (*Search your library*) with a scope picker *All · Models · Prints · Captures*; the last row of results is *Search everywhere for "…"*.
- *Continue*: a kept plate (below), full width on iPad.
- The grid: thumbnails from `QLThumbnailGenerator` (the app's own thumbnail extension already renders STL, 3MF, OBJ and G-code), cached by file and modification date; name and one line ("1 model · printed 3 h 12 m", "Capture · 3 photos · 4 sizes").
- *Folders* at the bottom when there's more than one.
- **The empty Library:** "Everything you have, in one place", *Find a Model* (Discover), *Import a File*, *Use a folder you already have*, and where new projects save.

**A project page**
- The model big, its file line and its folder (when there's more than one), **Slice** (opens it on the plate, slices into its iteration folder as today).
- *Prints*: each slice record in words, with **Print Again** (through the preflight, D-17, when a printer is set up; Export otherwise).
- *Captures*; *Show in Files* at the bottom. Raw folder names only there.

**The plate's front doors**
- *New Plate* in Library's ＋ menu; *Slice* on a project; *Open on the Plate* on Discover's model page is D's (round 3).
- **Keep this plate?** when closing a plate with unsaved changes: *Keep* writes it to the app's own `Application Support/Plates/` as a 3MF (MeshKit's `Export`, transforms included) with a small JSON beside it (title, printer, settings, time), and it shows under *Continue*; *Discard* drops it. Opening it from *Continue* restores the plate. One kept plate at a time at first; more later if wanted.

**Saving, said once**
- Every save shows where it goes (*Save to: Thingforge ▾*, choosable), and the first save ever shows a one-time note: "Saved to iCloud Drive › Thingforge. Change where new projects go from Library's title."

**The welcome** (forge `design/app-guides/`, then the app's synced copy)
- Drop the *Where projects live* step from `welcome.json`; the summary's storage line becomes "New projects save to … Change that from Library's title, any time."
- Reword `tour.projects` and `help/projects-folder.md` for Library and added folders.

**Words** that change: the tab and every "Projects" people read (Spotlight, Shortcuts' phrases, problem reports' tags, the share sheet's "Show Projects") become Library; *Add to Projects* becomes *Add to Library*.

**Tests and checks**
- `ProjectsStore`: several folders, the save location, the migration from one bookmark, a folder that disappears; Swift Testing with temporary folders.
- The kept plate: write and restore round-trip.
- Snapshots of Library, the title menu, the empty state and a project page at every layout class and with accessibility text (none exist for Projects today).
- By hand on the iPhone 17e and the iPad simulators: add a folder, choose Save Here, save from Create, keep a plate and continue it.

## B. Tab bar and Search
Mockups: round 2, Flow 1 (1.1–1.3), Flow 3 (3.1–3.3, 3.5; not 3.4).

**The tab bar**
- Five ordinary tabs: Discover · Create · Library · Printer · Search (`Tab("Search", systemImage: "magnifyingglass", value: .search)`, without the search role); the sidebar-adaptable style stays.
- **The current-print bar** (`tabViewBottomAccessory`, the roadmap's open "current-print accessory" item): file, progress, time left, pause; tap opens Printer. Shown only while the selected printer is printing; hidden on Create (until C narrows that to the camera page).
- The minimised tab bar while scrolling (`tabBarMinimizeBehavior(.onScrollDown)`): the selected tab and the print bar, as round 3 redraws 1.2.
- **The iPad sidebar** (`TabSection`): under Library its sections (Continue, Models, Prints, Captures) and its folders; under Printer each saved printer with its state; Settings at the bottom. Sidebar-only entries route through `AppRouter.libraryFilter` and the printer library.

**Search**
- The page keeps its field at the top, always visible (`.searchable(placement: .navigationBarDrawer(displayMode: .always))`, as today).
- **Browse before typing:** category tiles (forge `catalog/categories.json`, as Discover uses them now), *Sources* (Featured, Thingforge Originals, each signed-in or not site with its state and *Sign In*), *Your library* (Models, Prints, Captures, Folders, with counts: they open Library with the filter), *Printer* (Files, Macros, History, when one is set up), *Help* (today's list). Two columns on iPhone; on iPad the same sections in a wider grid.
- **Results:** today's federated search grouped by source, plus *Printer files* (the selected printer's file list, when connected) and *Help*. Captures and Settings pages can follow; not needed for the first PR.
- `AppRouter.searchQuery`: other tabs' *Search everywhere for "…"* lands here with the query filled in.
- Discover keeps its own category section until D moves it; Search links to the same category pages.

**Tests and checks**
- Snapshots of Search's Browse page and results at every layout class and with accessibility text (two Search snapshots exist today); the tab bar on Printer, scrolled (minimised) and on iPad with the sidebar.
- The print bar's appearance and hiding: a test with the demo printer printing and idle.
- By hand: VoiceOver reads five tabs; the bar at the largest text size on the iPhone 17e.

## C, D and E: after round 3
- **C. Create** (D-45 update; round 2 Flows 4–6 and 9, as round 3 changes them): the two goals replacing the five modes (Hybrid's "everything at once" becomes how Part works); the typing page first until the camera is used; the camera page's four rows; full screen; *Type* and *Camera* switching; the panel titled with the description; *Undo* while measuring; the print bar hidden on the camera page. The depth overlay, review and Camera Control wait for E. Builds on the describe field fix ([#126](https://github.com/h3ckman/forge-ios/pull/126)).
- **D. Discover** (D-33 update; round 2 Flow 10 as round 3 changes it; with the catalogue work): the home's order and sign-in card, categories moved to Search, the model page with actions first, *Open on the Plate* with the size chooser, formatted descriptions, the on-device render for models without a picture.
- **E. Camera and depth:** a plan of its own, `docs/plans/create-camera.md`, written when C is done, from the rework plan's §7: the mesh and object box, depth in photos, macro and lens switching in Scan's photo mode, Camera Control, tap to focus, the review before building, each with its device check (A17 Pro and later, thermal, a real iPhone with LiDAR).

## Steps, in order
| # | Step | Issue | State |
|---|---|---|---|
| 1 | Merge #120 and forge#98; answer the open questions | forge-ios#119, forge#97 | waiting for Alex |
| 2 | A. Library, in its own session | to open | not started |
| 3 | B. Tab bar and Search, in its own session | to open | not started |
| 4 | Round 3 imported and checked | forge-ios#119 | waiting for the design tool |
| 5 | C. Create | to open | after 4 |
| 6 | D. Discover | to open | after 4 |
| 7 | E. Camera and depth: its plan, then the work | to open | after 5 |

## How we'll know it's done
- A fresh install asks nothing about storage; its first save says where it went; adding a folder asks once and Library shows its projects.
- Search sits in the tab bar as the fifth of five equal tabs and shows Browse before typing.
- The print bar shows only while something prints, and never covers content.
- Closing a plate with changes asks to keep it, and a kept plate continues from Library.
- Snapshots at every layout class for every new screen; checked by hand on the iPhone 17e and an iPad.

## Open questions for Alex
1. **iCloud now or later?** Turn on the iCloud container now (your Apple developer account; then *iCloud Drive › Thingforge* is the default), or ship A with *On My iPhone › Thingforge* as the default and switch when the account is set up?
2. **One kept plate or several?** The plan starts with one (*Continue* shows it); several means a small list.
3. **Start both sessions now**, or Library first and Search after?

<!-- When it's finished: set **Status:** done (<date>), add the line below, move anything lasting into a decision or a kept-current doc, and move this file to docs/plans/done/ (git mv). Never delete a plan. -->
<!-- **Outcome:** <what landed, what didn't, where it lives now> -->
