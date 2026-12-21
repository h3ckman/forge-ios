# Files and AR: Forge's files across iOS

_Status: first version built ([forge-ios#47](https://github.com/h3ckman/forge-ios/issues/47)), 2026-12-11. Shared plan in `forge`: `docs/research/apple-frameworks.md` (Quick Look, share extension, AR Quick Look / RealityKit), D-12 (project storage), D-24, D-33, D-42._

STL, 3MF, OBJ and G-code are first-class files on the iPhone and iPad: Files, Mail and Messages preview them in 3D and show thumbnails, the share sheet saves them (and links to them) into a project, Files opens them in Thingforge in place, and the Workspace shows a model life size through the camera.

## The pieces
| Piece | Target / code | What it does |
|---|---|---|
| Document types | `App/Info.plist` (`CFBundleDocumentTypes`, `UTImportedTypeDeclarations`) | Files, Mail and AirDrop hand STL, 3MF, OBJ and G-code to Thingforge (its icon in their share sheet), which opens them in place (`LSSupportsOpeningDocumentsInPlace`, `AppRouter.openFile`): models on a new plate, G-code in the G-code viewer (`GCodeViewerView`; `GCodeFileView` while the rebuilt screens are off). Nothing is copied. |
| Quick Look preview | `ForgePreview` (`Extensions/Preview`) | Models: turn, zoom, double-tap to reset (`ModelView` in ModelViewerWGPU, drawn by Sampo3D's wgpu renderer), at most 300 000 triangles (`PreviewViewController.maxTriangles`), with the size in mm and the triangle count. G-code: SlicerKit's `GCodePreview` with the token palette, with time, filament, layers and slicer from the header. |
| Quick Look thumbnail | `ForgeThumbnail` (`Extensions/Thumbnail`) | The slicer's embedded picture when there is one (3MF package thumbnail or Orca/Bambu/Prusa names; G-code PNG, JPEG or QOI); else the model or toolpath drawn on the CPU: the model by Sampo3D's `ViewportSnapshot` (`ModelSnapshot` in ModelViewer), at most 40 000 triangles and 512 pixels a side, scaled up to a larger request (`ThumbnailProvider.maxTriangles`, `ModelSnapshot.thumbnailPixels`); the toolpath by `GCodeThumbnail`, framed by Sampo3D's camera. |
| Share extension | `ForgeShare` (`Extensions/Share`) | *Save to Thingforge* for STL, 3MF, OBJ, G-code and USDZ files, links straight to such files (downloaded to disk), and model pages. Add To picks a new project (named after the item) or an existing one. Its sheet: [`ui/screens.md`](../ui/screens.md), *Share extension*. |
| View in AR | `ARModelFile` + `.arQuickLook` (ModelViewer), Workspace toolbar | The selected object, or the whole plate, written as a life-size USDZ and shown in AR Quick Look: its AR tab puts it on a table or the floor at 1:1 ([#65](https://github.com/h3ckman/forge-ios/issues/65)). |

**One interaction layer for every 3D view.** The plate canvas, View in 3D and the Quick Look preview move the same way: Sampo3D's `ViewportView`, `ViewportInput` and `ViewportCamera` (forge D-52) take every gesture, key and pointer (one finger or the pointer orbits, two fingers pan, pinch or the wheel zooms, a double tap goes home) and draw with its wgpu renderer (forge D-56). The plate adds object editing on top (`PlateEditor`); View in 3D and the preview only move the camera (`ModelView`), whose home view frames the model's bounds and refits as the view resizes until the person moves it. Still pictures (thumbnails, catalog cards, kept plates) are Sampo3D's CPU snapshots from the same camera. AR is AR Quick Look's own view, with its own gestures. The G-code preview is SlicerKit's `GCodePreview`, with its own camera; it moves to the shared camera when the Workspace's open item, "sharing the plate canvas's camera", lands.

`Extensions/Shared` is compiled into the app and both Quick Look extensions: the G-code palette from the tokens (`ForgeGCodePalette`), the header facts (`GCodeFacts`), and the G-code thumbnail renderer with a QOI decoder written from the format's spec.

## Types
| Format | Type identifier | Declared as |
|---|---|---|
| STL | `public.standard-tesselated-geometry-format` | Apple's own (ModelIO); imported, so older systems know it too |
| OBJ | `public.geometry-definition-format` | Apple's own; imported |
| 3MF | `com.microsoft.3mf` | Imported (the system has no 3MF type; `.3mf` resolves to a dynamic type without it) |
| G-code (`.gcode`, `.gco`, `.g`) | `org.reprap.gcode` | Imported (no system type); conforms to `public.plain-text` |
| USDZ | `com.pixar.universal-scene-description-mobile` | The system's; the share extension takes it, Files doesn't offer Forge for it. Library lists `.usdz` files (as models, so a folder of captures is a project) and opens them in Quick Look; the plate doesn't read them yet |

Imported, not exported: Forge doesn't own these formats, so a declaration from the system or another app wins. Binary G-code (`.bgcode`) is left out until GCodeKit reads it.

## Where projects are: the Library's folders (D-12 rev 6)
_Built in [forge-ios#139](https://github.com/h3ckman/forge-ios/issues/139), 2026-12-12._

The Library reads **several folders** and saves into **one**:
- **The app's own folder**, *On My iPhone › Thingforge* (the app's Documents), is always there and is where new projects save on a fresh install: nothing leaves the device until the person chooses.
- **Added folders** come from the folder picker and are kept as security-scoped bookmarks in a list (`LibraryFolderList` in `ProjectStore`, `UserDefaults` keys `library.folders` and `library.saveLocation`). Each keeps its last known path and name, so a folder that was deleted or whose access ended stays listed as unreachable (`LibraryFolder.isReachable`), is skipped when reading, and is named in the Library's note until it's added again or removed. Removing a folder only stops showing it; its files are untouched (D-12).
- **The save location** is exactly one of them. While an added save location can't be reached, saving falls back to the app's own folder; the choice comes back with the folder.
- **Migration:** the single bookmark from before (`projects.folderBookmark`) becomes an added folder that is the save location, once.

**Reading a folder** ([forge-ios#62](https://github.com/h3ckman/forge-ios/issues/62)): only directory listings and file attributes are read, never contents, so nothing downloads; files that are only iCloud placeholders download only when opened. The root's own files show at once and each top-level folder appears as it's read (four at a time, each listing on its own thread, since an iCloud folder that hasn't been listed on the device waits on the network). Code checkouts are skipped and nothing deeper than ten levels is read. A read that takes over 30 s stops and says which folders iCloud hasn't listed yet; Read Again and pull to refresh restart it, and the app, Spotlight and the intents share one read.

`ProjectsStore` (app) reads every reachable folder side by side with the same scanner, keeps each folder's group (`libraries`) and shows them merged (`state`); `folder(of:)` says which folder a project is in and `location(of:)` opens the right security scope for reading a file or slicing into a project. Every writer (Create's save, Make a model, the share sheet, Discover's *Add to Library*) saves into `ProjectsStore.shared.saveLocation` through `ProjectWriter`, which announces each new project (`ProjectWriter.didCreateProject`).

**Saving, said once.** After the first project ever saved into the app's own folder, `.firstSaveNote()` (on the root view) shows *Saved on this iPhone. Keep projects in iCloud Drive instead, to see them on your other devices?* once, answered either way. *Use iCloud Drive* makes the app's own *iCloud Drive › Thingforge* the save location when the iCloud container is on (`url(forUbiquityContainerIdentifier:)`); until Alex's developer account turns it on, it opens the folder picker so the person picks a folder in iCloud Drive. If the first save went to a folder the person had already chosen, the note never shows. `SaveToRow` (*Save to: Thingforge ▾*) shows and changes the save location wherever a saver wants it. Existing projects never move (D-12).

## The share extension and the save location (D-12)
The extension can't reach the Library's folders: their security-scoped bookmarks belong to the app. So the share is a hand-off through the app group (`group.app.thingforge`, `FORGE_APP_GROUP` in `Config/Base.xcconfig`):
1. The extension copies the shared files, or downloads linked files straight to disk, into `Inbox/pending-<uuid>/files/`, then writes `request.json` (`ShareRequest`: files, link, title, target project) last.
2. The person picks *New Project* in Add To (named after the shared item) or one of their projects; the app keeps that list in `Inbox/projects.json` each time it reads the save location (`SharedImports.publish`), which is where the request is filed.
3. When Forge is next active it files every waiting request (`ShareInbox.file`): a new project through `ProjectWriter`, or the files added to the chosen project under free names (`hook 2.stl`), with one coordinated write each. `forge.json` gains `sources` (file, link, title, date: `ImportedSource`), so attribution travels with the project (D-33, D-42). An existing `forge.json` Forge can't read is left untouched; a project that's gone becomes a new one; paths can't leave the folder.
4. The shared originals are only read. Nothing is moved, renamed or replaced.

Pages (Printables, MakerWorld, …) are never scraped (D-33): a shared page becomes a project holding the link, and the extension says to download the files on the page and share them too. Author and licence come with the catalogue APIs later.

## Memory and large files
Quick Look and share extensions run under tight memory limits, so every path is bounded:
- **Models are read by Sampo3D's readers** (Sampo3DFormats) with a triangle limit on the read (`ViewportReadOptions.maximumTriangleCount`): 100 000 for thumbnails, 300 000 for the preview. A whole load peaks at about 31 MB and 70 MB at those limits (Release, on a Mac); Sampo3D's readers hold about 270–290 bytes a triangle while they read. A file over its limit is refused with "Open it in Thingforge", and so is one over 120 MB.
- **Binary STL over the limit** (most big downloads) is memory-mapped and reduced while it streams (`BinarySTLStream`, two passes: bounds, then vertex clustering into a grid sized for the budget). Only the reduced mesh is held: a 1-million-triangle, 50 MB file adds well under 60 MB at its peak (a test checks the process footprint) and takes about 2 s in a release build on a Mac. It's the app's one reader left, until Sampo3D can read within a memory budget ([h3ckman/sampo-3d#69](https://github.com/h3ckman/sampo-3d/issues/69)).
- **Budgets:** preview 300 000 triangles; thumbnail 40 000 (drawn by Sampo3D's CPU snapshot, at most 512 pixels a side); AR 300 000.
- **G-code:** the preview parses files up to 48 MB (about 40 bytes a move, 28 on the GPU); larger ones show the header facts and embedded thumbnail. The thumbnail reads only the header and tail for an embedded picture, and draws the toolpath only up to 24 MB.
- **Share:** files are copied or downloaded to disk, never read into memory.

## AR
*View in AR* hands the model to **AR Quick Look** ([#65](https://github.com/h3ckman/forge-ios/issues/65)):
1. `ARContent` takes the selected object (or the whole plate) as placed, reduced to 300 000 triangles.
2. `ARModelFile.write` bakes `ARPlacement.transform(for:)` into the vertices (`ARPlacement.placedMesh`): the model's millimetres, Z-up (D-15) become metres, Y-up (×0.001, −90° about X, which carries +Z to +Y and +Y to −Z), with the footprint's center on the origin and the lowest point on it, the way it sits on the bed. It writes a USD layer that states `metersPerUnit = 1` and `upAxis = "Y"`, face normals (flat, like printed facets), `doubleSided` (STL faces are often wound the wrong way) and one plain material, and packages it with USDKit (`USDStage.exportPackage`) into `tmp/AR/<model name>.usdz`. The file passes `usdchecker --arkit`.
3. `.arQuickLook($file)` presents `QLPreviewController` with an `ARQuickLookPreviewItem` whose `allowsContentScaling` is off, from the window's top view controller. Quick Look opens in its Object view; its **AR** tab finds a surface with Apple's coaching, places the model where you point, shows its shadow and says when tracking is poor. Closing Quick Look ends its AR session and clears the binding.

**Why Quick Look and not our own view:** the first device test ([report](../reports/2026-12-11-first-device-test.md), §8) found our RealityKit view black for 2 s, never placing the model, leaving the camera image behind after closing, and its card's title under the close button. Placement, coaching, tracking messages and teardown are what AR Quick Look already does well, and it keeps life-size placement with scaling off; we keep only the file. What we gave up: the size readout over the camera (the Workspace inspector and the Quick Look preview extension still show it) and our turntable drag (Quick Look has its own rotate gesture). RealityKit's `Entity.write(to:)` was tried first: it writes a `.reality` file, not USDZ, whatever the extension.

**Check on a device:** the simulator has no AR Quick Look renderer; it shows the file's name and type only.

**Check fit, later:** place the model beside or against the real object it's for. Next steps: a second anchor on the real object (tap two points, or LiDAR's mesh), snapping the model's chosen face to a detected plane, a live gap readout between the two, and nudging in 0.1 mm steps; then send the adjusted scale or offset back to the plate as an edit. This builds on Create's LiDAR measuring (D-45) and on the shape operations in D-51. AR Quick Look can't do this, so *check fit* brings back a view of our own: an `ARSession` with horizontal plane detection, `ARCoachingOverlayView`, placement on the first plane or a tap, tracking-state messages, and the session paused when the view goes away (what the first version lacked).

## Not done yet
- Checked on a real iPhone and iPad: the Quick Look extensions in Files, Mail and Messages; AR on a table. The simulator shows neither AR nor Quick Look extensions in Files reliably.
- `.bgcode`; *Slice in Thingforge* as a second share action. (Projects are in Spotlight as App Intents entities: [`system-surfaces.md`](system-surfaces.md).)
- Discover's Saved list for shared links (Discover v1, D-33).
