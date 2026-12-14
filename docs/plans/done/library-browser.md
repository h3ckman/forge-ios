# Plan: Library as a file browser, files open in 3D ([h3ckman/forge-ios#211](https://github.com/h3ckman/forge-ios/issues/211))

**Status:** done (2026-12-13), questions settled with Alex · **Updated:** 2026-12-13

**Outcome:** landed in one PR on forge-ios#211: Library browses the scanner's tree (locations root, folder and project pages, path title menu), the View menu with Icons · List · Columns and *Show Everything Inside*, kinds as search scopes, taps that open the plate / G-code viewer / Quick Look, Get Info as an inspector or sheet, and the iPad sidebar's Locations. What lasts is in `docs/ios-app.md` (Library tab) and forge D-33. Not done: Share in the context menu, and a check of the sidebar on an iPad simulator (snapshots can't draw it).

**Goal:** Library browses the person's folders the way the Files app does (real subfolders, projects, loose files, a path back up) with today's thumbnails, and tapping a file opens it in its 3D view. One view option flattens a folder into today's grid when that's what the person wants. Get Info keeps today's project page within reach.

**Why:** Alex, 2026-12-13: adding a parent folder dumps every model into one grid, with no way to browse subfolders, and a tap on a file opens an in-between page instead of the model. The navigation rework ([`navigation-rework.md`](../navigation-rework.md) §4) flattened Library; this brings browsing back without losing the previews.

## What's there (verified 2026-12-13)
- `ProjectScanner` already builds the real tree: groups → projects → loose files, project-part folders (`v1`, `stl`, `slices`…) folded into their project, code checkouts hidden, 10 levels. The UI throws it away: `LibraryContents.items` uses `allProjects` + `allLooseFiles`, and `ProjectsStore.merge` puts every folder's groups side by side under one root.
- A tap pushes `ProjectDetailView` (thumbnail, Slice, Prints with Print Again, Captures, Show in Files). The plate opens through `openWorkspace`; standalone G-code through `router.gcodeFile` (`GCodeFileView`), reachable from Files only. USDZ isn't scanned.
- The iPad sidebar is the `sidebarAdaptable` `TabView`'s: Library's Models · Prints · Captures and a *Folders* section, but `SidebarFolder.current` lists only the save location, not the added folders.
- The old browser's `GroupList` (last at `23a3188`) pushed subfolders with Folders, Projects and Loose files sections.

## The design (Files-app conventions, standard SwiftUI controls)
1. **Browse the real tree.** Library's root shows *Continue*, then each added folder as a location row (with its place, *Saving here* on the save location). With only one folder, the root shows that folder's contents directly. Inside a location: its subfolders (category folders, as folders with a count), its projects (thumbnail plus a small project badge) and its loose files, each pushed on the tab's `NavigationStack`. A subfolder's title menu (`toolbarTitleMenu`) lists its parents to jump back, as Files does; the root's title menu keeps *Save new projects to*, *Add a Folder…* and *Show in Files*.
2. **Show Everything Inside** (a toggle in the View menu, remembered per folder, off by default): that folder and everything under it as today's flattened grid, with *Group by Project*. Adding a parent folder therefore never dumps everything at once.
3. **One View menu** (standard `Menu` with inline `Picker`s): Icons · List · Columns (regular width only); sort Name · Date Modified · Kind · Size; Folders First; Show Everything Inside; Group by Project (when flattened). The kind filter All · Models · Prints · Captures moves to `.searchScopes` (HIG audit, `docs/reports/2026-12-12-hig-audit.md`) and stays as smart rows in the iPad sidebar, where a smart row shows that kind across the whole Library, flattened. Search looks in the current folder and below, with a *Whole Library* scope and the existing *Search everywhere*.
4. **A tap opens the file.** STL/3MF/OBJ/STEP/AMF/PLY → the plate (`openWorkspace`) with that model, downloading from iCloud first with progress on the item; G-code → `GCodeFileView`; USDZ → Quick Look (`.quickLookPreview`, with AR), and the scanner learns `.usdz` as a model kind it lists but doesn't slice; SCAD, STEP, AMF and PLY → Get Info (the plate reads STL, 3MF and OBJ only). A **project** opens like a folder: its page shows Slice, Prints and Print Again at the top (today's project page), then its files by folder, each opening the same way.
5. **Get Info stays.** From the context menu, a swipe action and an ⓘ button on list rows: a sheet on compact widths, an `.inspector` on expanded and large widths. It holds today's project page content plus file facts (kind, size, modified, folder, iCloud state, slicer data for G-code). Context menu: Open, Print Again (G-code), Get Info, Show in Files (Share left for later: a file in an added folder needs its security scope while the share sheet reads it). Never rename, move or delete (forge D-12).
6. **iPad.** Keep the `sidebarAdaptable` `TabView` sidebar (it already is the Files-style sidebar; a `NavigationSplitView` inside a tab would give two sidebars): *Library* with Models · Prints · Captures, and *Locations* listing every folder Library reads (fixing `SidebarFolder.current`). The content column is the browser; Get Info in the inspector. Layout by size class only (forge D-25).
7. **Performance.** Still listings and attributes only, no downloads. Folder pages are built from the scanner's tree held in `ProjectsStore.libraries` (no new reads); counts and thumbnails are lazy. Don't regress forge-ios#176.

## Settled with Alex (2026-12-13)
1. Tapping a model opens **the plate** (one tap to 3D, slice from there); no separate light viewer.
2. Root: **locations when there are several folders, the folder's contents when there's one**.
3. USDZ captures open in **Quick Look** (system viewer with AR).
4. **Columns view on iPad is in the first pass** (Alex chose it over the default): a third choice in the View menu beside Icons and List, offered only at regular width. Each column is a folder's list; picking a folder opens the next column, picking a file shows its preview and facts in the last column, with Open there (Files' columns). When the path is deeper than the window, the newest columns that fit show (a horizontal scroll view gave the nested lists the navigation bar's inset twice).

## Steps, in order
| # | Step | Issue | State |
|---|---|---|---|
| 1 | This plan, open questions settled | forge-ios#211 | done |
| 2 | Browser: folder pages from the tree, locations root, path title menu, View menu, Show Everything Inside, search scopes | forge-ios#211 | done |
| 3 | Open in 3D: plate, G-code viewer, Quick Look for USDZ (`.usdz` in `ProjectFormat`), project pages with files | forge-ios#211 | done |
| 4 | Get Info: sheet / inspector, context menu, swipe, ⓘ | forge-ios#211 | done |
| 5 | iPad: sidebar Locations from `ProjectsStore.folders`, smart rows; Columns view | forge-ios#211 | done |
| 6 | Snapshots (`LibrarySnapshotTests`: root, folder, flattened, project page, Get Info; compact, expanded, compact-ax, plus where it branches) | forge-ios#211 | done |
| 7 | Docs: `docs/ios-app.md` Library, `docs/files-and-ar.md`; forge D-33's Library line, `docs/ui-design.md` sidebar | forge-ios#211 | done |

## How we'll know it's done
- With a parent folder added, Library shows its subfolders; drilling in reaches every project and loose file, and the title menu jumps back up.
- *Show Everything Inside* on that folder gives today's grid for it.
- Tapping an STL opens the plate with it; a G-code opens the toolpath viewer; a USDZ opens Quick Look.
- Get Info reaches a project's prints and Print Again on iPhone (sheet) and iPad (inspector).
- `LibrarySnapshotTests` pass at the listed layouts; the `Forge` test plan passes.

<!-- When it's finished: set **Status:** done (<date>), add the line below, move anything lasting into a decision or a kept-current doc, and move this file to docs/plans/done/ (git mv). Never delete a plan. -->
