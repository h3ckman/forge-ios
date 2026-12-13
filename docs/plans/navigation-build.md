# Plan: building the navigation rework ([h3ckman/forge-ios#119](https://github.com/h3ckman/forge-ios/issues/119))

**Status:** In progress: round 3 is in and is the reference; the work is split into nine parallel sessions (started 2026-12-12) · **Updated:** 2026-12-12

**Goal:** the app matches the decided design (forge D-33 update, D-12 rev 6, D-45 update; forge [#98](https://github.com/h3ckman/forge/pull/98)) and the mockups in [`mockups/navigation-rework/`](../mockups/navigation-rework/README.md): Library in place of Projects, Search as an ordinary fifth tab with Browse, the plate's front doors; then, after round 3, Create and Discover's model page; the camera work under its own plan. The design and the reasons are in [`navigation-rework.md`](navigation-rework.md); this plan is how the code gets there.

## Sessions (Alex: as many in parallel as the files allow)
Round 3 ([`mockups/navigation-rework/round-3/`](../mockups/navigation-rework/README.md), notes under each frame; check in [`reports/2026-12-12-mockups-round-3.md`](../reports/2026-12-12-mockups-round-3.md)) is the reference. Each session has its own worktree, issue and PR, owns the files listed, and talks to the others only through the interfaces below. Sections A–D further down describe what each piece contains.

| Session | Builds | Owns | Waits on |
|---|---|---|---|
| **A1 · Storage** | D-12 rev 6: several folders and one save location, the migration from one bookmark, the save location for every writer, *Save to* and the first-save note with its iCloud offer | `Packages/ProjectStore/`, `ProjectsStore.swift`'s storage, `SharedImports.swift`, the one line in `CreateView.save()` and Make a model's save that resolve the location | nothing |
| **A2 · Library screen** | Library's screen: title menu, ＋ and sort menus, search with scopes and *Search everywhere*, the grid with thumbnails, list view, the empty state, the project page with Slice and Print Again; iPad layout | `App/Sources/Projects/` except the storage in `ProjectsStore.swift` | A1's interface (stub until it lands) |
| **A3 · Kept plates** | *Keep this plate?* on closing, kept plates as 3MF plus JSON in Application Support, *Continue* in Library | `WorkspaceView.swift`'s close, `OpenWorkspace.swift`, new `KeptPlates` files; inserts *Continue* into Library after A2 merges | A2 for the last step |
| **A4 · Words and welcome** | The welcome without the folder step, `tour.projects` and `help/projects-folder.md` (forge `design/app-guides/`, then the app's synced copy); "Projects" → "Library" in Shortcuts, Spotlight and problem reports | forge `design/app-guides/`, the app's guide content, `App/Sources/Intents/`, `App/Sources/ProblemReports/`, `ProjectIndex` wording | nothing |
| **B1 · Tab bar** | Five ordinary tabs, the current-print bar (shown only while printing; hidden on Printer and wherever a screen asks), the minimised bar, the iPad sidebar with Library's sections, folders and printers; the share sheet's alert wording | `RootView.swift`, `AppRouter.swift`, new `System/PrintAccessory*` | A1's folder list for the sidebar (stub until it lands) |
| **B2 · Search** | Search's page: Browse (categories, sources with sign-in, your library, printer, help) and results with printer files | `Discover/SearchView.swift`, new `Search/` files | B1's router fields (stub until they land) |
| **C · Create** | Two goals in place of five modes, the typing page first, the camera page's four rows, full screen, *Type* and *Camera*, the panel titled with the description, *Undo*, the phone on its side; asks to hide the print bar on the camera page | `App/Sources/Create/` (not `ObjectCaptureFlow` or the scan files beyond the goal switch), `spec/capture.schema.json`'s mode, `ProjectFormat`'s `CaptureMode` | #126 merged (the describe field) |
| **D1 · Discover home** | The varied order, short shelves per source, the NASA shelf lower, the sign-in card, *Browse by Category* opening Search, *Continue* in place of *Recent projects* | `Discover/DiscoverView.swift`, `DiscoverModel.swift`, the home's card files | B1's router fields |
| **D2 · Model page** | Actions first, *Open on the Plate* with the size chooser, *Add to Library*, one link out, licence line, formatted descriptions (Markdown and HTML), files, the on-device render for models without a picture; iPad two columns | `Discover/CatalogItemView.swift`, `CatalogActions.swift`, new model-page files | nothing |

Later: **E · Camera and depth**, planned in [`create-camera.md`](create-camera.md) (an engine split first, then four sessions in parallel); it starts when C is done: (the mesh and object box, depth in photos, macro and lenses, Camera Control, tap to focus, the review before building), with device checks.

**Interfaces between sessions** (whoever lands second rebases; each is a few lines):
- **Storage (A1):** `ProjectsStore.folders: [LibraryFolder]` (`id`, `url`, `name`, `isAppFolder`, `isSaveLocation`), `saveLocation: ProjectLocation`, `addFolder(_ url: URL, saveHere: Bool) async`, `setSaveLocation(_ id: LibraryFolder.ID)`, `removeFolder(_ id:)`; each `Project` knows its folder. Writers call `ProjectsStore.shared.saveLocation`. A1 also provides the first-save note as a view any saver can show.
- **Router (B1):** `AppRouter.searchQuery: String?` (switches to Search with the query), `AppRouter.libraryFilter: LibraryFilter?` (`.all`, `.models`, `.prints`, `.captures`, `.folder(id)`), `RootView.Section.projects` stays the Library tab's value.
- **The print bar (B1):** a view modifier `.hidesPrintBar()` that a screen applies to hide it (Create's camera page, Printer).
- **Kept plates (A3):** `KeptPlates.shared` (`plates`, `keep(_:)`, `restore(_:)`, `discard(_:)`) and a `ContinueSection` view.
- **Categories:** B2 shows them in Search; D1 removes them from Discover and links to Search.
- **Testing:** each session runs app tests on its own simulator clone (`xcrun simctl create "iPhone 18 Pro Max <session>" "iPhone 18 Pro Max"`), deleted afterwards, so parallel runs don't crash each other; snapshot references are recorded on that device type. Build with a `-derivedDataPath` of its own.
- **PRs:** each starts from the branch with this plan and the mockups (`docs/navigation-rework-plan`, PR [#120](https://github.com/h3ckman/forge-ios/pull/120)) and says it depends on #120 until #120 merges.

## Before they start
1. **Merge** draft PR [#120](https://github.com/h3ckman/forge-ios/pull/120) (the plans, the mockups, the tools) and forge [#98](https://github.com/h3ckman/forge/pull/98) (the decisions), so both sessions start from main with the mockups and decisions in place. [#126](https://github.com/h3ckman/forge-ios/pull/126) (the describe field) can merge any time; neither session touches Create.
2. **iCloud** (decided): *On My iPhone* is the default, so nothing waits on the iCloud container. The project defines `iCloud.app.thingforge` but leaves the capability off (`docs/guides/testflight.md`); when Alex's developer account turns it on, the app's own iCloud folder becomes what the first-save note offers.

## A. Library
Mockups: round 2, Flow 2 (2.1–2.7), Flow 7 (7.1, 7.2, 7.5–7.7), Flow 8 (8.1–8.5); notes under each frame in `round-2/index.html`.

**Storage (D-12 rev 6)**
- `ProjectsStore` goes from one location to **several folders plus one save location**: the app's own folder *On My iPhone › Thingforge* is always there and is the default save location (D-12 rev 6: nothing leaves the device until the person chooses); added folders are bookmarks kept as a list (`ProjectLocationBookmark` grows into a small list store); one of them is marked as where new projects save. An existing single bookmark from before becomes an added folder that is the save location (rev 6's migration rule).
- Library reads every folder (the existing scanner, per folder) and merges the results, each project knowing its folder.
- Every writer (`CaptureSession.save`, Make a model's save, Discover's *Add to Library*, `SharedImports` from the share extension) asks the store for the save location instead of resolving the bookmark itself (today `CreateView.save()` does that).
- **iCloud, offered after the first save:** "Saved on this iPhone. Keep projects in iCloud Drive instead, to see them on your other devices?" One tap makes iCloud the save location: the app's own *iCloud Drive › Thingforge* when the iCloud container is on (`FileManager.url(forUbiquityContainerIdentifier:)` off the main thread, `Documents/`, `NSMetadataQuery`), and until then the folder picker opened in iCloud Drive. The same choice in Library's title menu. Existing projects aren't moved (D-12: Forge never moves files).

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
- **Keep this plate?** when closing a plate with unsaved changes: *Keep* writes it to the app's own `Application Support/Plates/` as a 3MF (MeshKit's `Export`, transforms included) with a small JSON beside it (title, printer, settings, time), and it shows under *Continue*; *Discard* drops it. Opening it from *Continue* restores the plate. Several kept plates, newest first; *Continue* shows the latest with *See All* when there are more (a kept plate nobody opens for 30 days can be offered for clearing).

**Saving, said once**
- Every save shows where it goes (*Save to: Thingforge ▾*, choosable), and the first save ever shows the one-time note with the iCloud offer above. The mockups' copy ("Saved to iCloud Drive › Thingforge") predates this decision; the words here win.

**The welcome** (forge `design/app-guides/`, then the app's synced copy) — since replaced by the one-screen welcome ([`done/first-launch.md`](done/first-launch.md), [#196](https://github.com/h3ckman/forge-ios/issues/196))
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
- The minimised tab bar while scrolling: dropped, the tab bar stays visible (Alex, 2026-12-12).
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

## C, D and E
- **C. Create** (D-45 update; round 2 Flows 4–6 and 9, as round 3 changes them): the two goals replacing the five modes (Hybrid's "everything at once" becomes how Part works); the typing page first until the camera is used; the camera page's four rows; full screen; *Type* and *Camera* switching; the panel titled with the description; *Undo* while measuring; the print bar hidden on the camera page. The depth overlay, review and Camera Control wait for E. Builds on the describe field fix ([#126](https://github.com/h3ckman/forge-ios/pull/126)).
- **D. Discover** (D-33 update; round 2 Flow 10 as round 3 changes it; with the catalogue work): the home's order and sign-in card, categories moved to Search, the model page with actions first, *Open on the Plate* with the size chooser, formatted descriptions, the on-device render for models without a picture.
- **E. Camera and depth:** a plan of its own, `docs/plans/create-camera.md`, written when C is done, from the rework plan's §7: the mesh and object box, depth in photos, macro and lens switching in Scan's photo mode, Camera Control, tap to focus, the review before building, each with its device check (A17 Pro and later, thermal, a real iPhone with LiDAR).

## Steps, in order
| # | Step | Issue | State |
|---|---|---|---|
| 1 | Round 3 imported and checked | forge-ios#119 | done |
| 2 | Sessions A1, A2, A3, A4, B1, B2, C, D1, D2 in parallel | one each | starting |
| 3 | Merge #120 (this plan, the mockups) and forge#98 (the decisions) | forge-ios#119, forge#97 | waiting for Alex |
| 4 | E · Camera and depth: [`create-camera.md`](create-camera.md) | forge-ios#142 | planned; starts after C |

## How we'll know it's done
- A fresh install asks nothing about storage; its first save says where it went; adding a folder asks once and Library shows its projects.
- Search sits in the tab bar as the fifth of five equal tabs and shows Browse before typing.
- The print bar shows only while something prints, and never covers content.
- Closing a plate with changes asks to keep it, and a kept plate continues from Library.
- Snapshots at every layout class for every new screen; checked by hand on the iPhone 17e and an iPad.

## Decided along the way (Alex, 2026-12-12)
- *On My iPhone* by default, iCloud offered after the first save (D-12 rev 6).
- Several kept plates rather than one (the default proposed while Alex asked what the choice meant; his to change).
- As many parallel sessions as the files allow; sessions may split their own work further.

<!-- When it's finished: set **Status:** done (<date>), add the line below, move anything lasting into a decision or a kept-current doc, and move this file to docs/plans/done/ (git mv). Never delete a plan. -->
<!-- **Outcome:** <what landed, what didn't, where it lives now> -->
