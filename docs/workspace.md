# The Workspace: Prepare, slicing, and Preview

_Status: Prepare built (forge-ios#12), 2026-12-10; on-device slicing, Preview and the hand-off to printing built (forge-ios#33), 2026-12-11; on SlicerKit 0.0.2 with the G-code guard and common settings (forge-ios#51), 2026-12-11. The design is forge `docs/ui-design.md` ("The Workspace", "The 3D canvas, the same everywhere"); the review behind the controls is forge `docs/research/ux-landscape.md` ("Plate canvas: what Forge takes"). This page records how it's built and the numbers it uses._

## What's there
- **Prepare mode:** import STL, 3MF, and OBJ (Files picker, drag and drop, a model file in Projects, or a 20 mm test cube); move, rotate, and scale with gizmos or exact numbers; lay flat (automatic, or pick a face); center; arrange; duplicate; delete; undo and redo; a fit check against the saved printer's build volume (the Ender 3 Pro's 235 × 235 × 250 mm without one); **Slice** on the device with OrcaSlicer 2.5.3 through SlicerKit (below).
- **Preview mode:** the slice's G-code in SlicerKit's `GCodePreview` (layer and move sliders, colored by the G-code tokens), available once a slice has G-code.
- **Print / Export:** the preflight and Upload and print on the saved printer, or Export (share, Files, an SD card) for any printer.
- **Entry points:** Create › *Import a model* / *Start with a test cube*; tapping a model file in a project (slices are then saved into that model's iteration folder). Each opens a full-screen Workspace with its own `WorkspaceModel`, so each iPad window has its own (D-25).

## Layout by window size (D-25)
`WorkspaceArrangement` decides from the window's size, never the device:

| Window | Arrangement |
|---|---|
| Compact width | Canvas full screen; the inspector in a bottom sheet with detents 150 pt / medium / large; the canvas stays usable up to the medium detent. Pushing a page grows the sheet: medium for an object, large for a list or Print |
| Compact height (phone landscape) | Canvas, with the inspector as a 320 pt side panel over the canvas's navigation stack, which the toolbar shows and hides |
| Medium | `NavigationSplitView` (object list, collapsed at first) + canvas + `.inspector` |
| Expanded, large | The same with the object list shown |

The Workspace draws nothing until it has measured its window, so a phone layout never flashes up in an iPad window. Changing class keeps everything (selection, camera, edits, slice): it all lives in `WorkspaceModel` and its `PlateEditor`.

## Packages and seams
- **`ModelViewer`** (`Packages/ModelViewer`, AGPL-3.0, Apple-only):
  - Geometry with no RealityKit, tested with `swift test`: `TriangleMesh`; `MeshImport` (STL binary and ASCII, OBJ, 3MF with units, build-item transforms, components, and the Production extension's `p:path`, through a small ZIP reader on Apple's Compression; all written from scratch); `ArchiveImport`, which unpacks a catalogue's zip archive with the same reader (models, STEP, G-code and guides, flat names, a size limit before anything is inflated); `Plate`, `PlateObject`, `ObjectTransform`, `MachineDefinition`; plate operations (drop to bed, center, lay flat, automatic lay flat, free-spot placement, arrange); `Snapping`; `PlateHistory`; ray picking; gizmo layout, hit tests, and drag solvers; `PlateEditor`, the `@Observable` state the canvas, list, and inspector share.
  - `OrbitCamera` (MPL-2.0, Foundation and simd only) so SlicerKit's GCodeKitUI can use the same camera.
  - The canvas (`#if os(iOS)`): `PlateCanvas` (a `RealityView` plus our own input layer), `CanvasScene` (entities), `CanvasInput` (UIKit gesture recognizers), `PlateCanvasControls`.
- **App** (`App/Sources/Workspace`): `WorkspaceModel`, `WorkspaceView`, `ObjectList`, `WorkspaceInspector` and `PrepareInspector`, menu-bar commands, previews.

### The inspector
`WorkspaceInspector` is a `NavigationStack` of its own, its path in `WorkspaceModel.inspectorPath` so every layout shows the same page. The first page (`PrepareInspector`, a `Form`): Slice and the result (once a slice is current, Preview and Print or Export lead and Slice Again steps back, so the phone's 150 pt detent always shows the next step; in Preview the first button reads Plate); the G-code check; *Print settings* (printer, Process and Filament with their full names, Layer height, Infill, Supports); the objects (phone) or the selected object (iPad, whose navigator lists them); and *Slicer and machine* behind a `DisclosureGroup` (the machine profile, the slicer, the build volume). Pushed pages: an object's name, position, rotation, size and actions (`ObjectInspector`; it follows the selection on the plate and closes when nothing is selected); the machine, process and filament lists (`ProfileList`, grouped by vendor, searchable, opened at the current choice); Print / Export (`SliceHandOffView`). Nothing stacks a second sheet over the phone's inspector sheet. On iPad the `.inspector` is attached to the split view, not the canvas, so its stack isn't folded into the detail column's; in phone landscape the panel sits over the canvas's stack for the same reason.
- **Slicing seam:** `PlateSlicing` (name, version, `profiles()`, `slice(_:) -> AsyncThrowingStream<SliceEvent, Error>`). The app uses `EngineSlicer` over `any SlicingEngine`; `SlicerEngines` is the one file that names OrcaSlicer. `StandInSlicer` (rough numbers, no G-code) and the tests' `FakeSlicer` are test doubles. Nothing here names a slicer setting.

## Slicing on the device (forge-ios#33)
SlicerKit **0.0.2** (pinned in `Forge.xcodeproj`; `SlicerKit`, `SlicerKitOrca`, `GCodeKitUI` linked to the app target only) with OrcaSlicer 2.5.3's engine, binary revision 2 (forge-ios#51 moved from 0.0.1).
- **Profiles:** the engine's bundled library (the Creality printers with their processes and filaments, and Orca's generic filaments). The inspector's *Print settings* section has Process and Filament; Machine is under *Slicer and machine*. `ProfileMatching` proposes them: the saved printer's `machine.profile` if set, else its model (an exact model before a longer one: Ender-3 Pro before Ender-3 S1 Pro) and nozzle, else the Ender-3 Pro 0.4; the `0.20mm Standard` process; the loaded material's `Generic … @System` filament, else PLA. Changing the machine keeps the process and filament when it offers them. Below them, **Layer height**, **Infill** and **Supports** (off, normal, tree) change the process through SlicerKit's common settings (`CommonSettings` in the seam, `configuration.common` in the adapter); each starts at the process's own value, shown beside it ("0.20 mm (process)"): `PlateSlicing.processValues(for:)` asks the engine for the resolved configuration (a `.resolvedSettings` request on a 10 mm probe cube, nothing sliced) and reads the common settings back through the engine's schema, so no setting name appears in the app. Layer heights run from a fifth to four fifths of the machine's nozzle in 0.04 mm steps. A change of profile or setting makes the result stale, like moving an object.
- **Each object goes in as a mesh in memory** (`Plate.Model(mesh:name:transform:)`) with its transform made relative to the bed's center, where SlicerKit places a model with no translation. The engine prints the plate as arranged and labels every object (exclude_object).
- **Progress and cancel:** the session's fraction and stage (localized: preparing, slicing layers, walls, infill, supports, writing G-code); Cancel and closing the Workspace cancel the engine job.
- **Background:** each slice asks for a `BGContinuedProcessingTask` (`<bundle id>.slice.<uuid>`, allowed by `BGTaskSchedulerPermittedIdentifiers`; strategy *fail*, so it runs now or not at all). The system shows its progress and can stop it; expiry cancels the slice with advice to slice again with Forge open.
- **Memory:** before slicing, `SlicingSession.estimate()` compares the plate's expected peak memory with what the app can still use; a plate that won't fit fails with SlicerKit's own message and advice (`insufficientMemory`). While slicing, SlicerKit cancels on critical memory pressure with the same error. `SliceActivity` watches memory itself only for Scan's reconstruction.
- **What a slice writes** (D-12, D-42): the engine writes `model.gcode` into a staging folder in Caches; the app adds `slice.json` (engine id, name, version, binary revision and licence; SlicerKit version; printer, process and filament ids and names; `settingsHash`, SlicerKit's SHA-256 of the resolved configuration (profiles, common settings and overrides together; equal hashes mean identical settings); the common settings changed (`common`); the estimates; warnings; the saved printer with its hardware snapshot) and `hardware.md`. Opened from a project, the folder is copied in one coordinated write to `<iteration>/slices/<yyyy-MM-ddTHHmm (UTC)>_<engine>-<version>_<process>_<filament>/`; the iteration is the model's folder, or the one above a part folder (`stl/`, `files/`, …). Nothing existing is replaced.
- **G-code check:** `GuardChecker` runs SlicerKit's `GCodeGuard` on each result, with the saved printer's build volume and nozzle when there is one (else the G-code's own header). Findings show under *G-code check*, failures first; any failure blocks Print and Export until a new slice passes.
- **Print:** *Print…* (*Export…* with no saved printer) opens a sheet that connects to the saved printer; *Upload and print…* pushes the existing preflight (requirements from the G-code header plus the filament's material), and only its Start button starts a print. *Upload without starting*, *Share…* and *Save to Files or SD card…* (the Export connector) need no printer. A stale result (the plate changed) or a failed check blocks the hand-off.

## Rendering (RealityKit)
- One root entity holds everything in printer millimeters, Z-up (D-15): `scale = 0.001`, rotated −90° about X. The G-code preview uses the same root.
- Objects are flat-shaded meshes built off the main actor (`MeshDescriptor`, three corners per triangle) and shared between undo steps. The bed is a 2 mm slab with a 10 mm grid (50 mm major lines); the build volume is drawn as edges.
- The canvas is always dark, like desktop slicers, so its colors are fixed rather than dynamic.
- **Camera steps skip SwiftUI** (forge-ios#58): `PlateEditor.camera` is not observed; each change calls `onCameraChange`, which moves the RealityKit camera and the gizmo and nothing else. Edits, selection and drags still bump `revision`, which redraws the canvas and re-syncs the objects. Fit checks read `TriangleMesh.bounds(linear:)`, which keeps the last few rotation-and-scale results per mesh, so a move costs no pass over the vertices. While a mesh is being built the canvas says *Loading model…*, and while a file is read the Workspace says *Opening model…* instead of *Nothing on the plate*.
- **Why not `realityViewCameraControls`:** it orbits the whole view, can't tell a drag on a handle from a drag on empty space, isn't Z-up, and has no shared home view. **Why not `ManipulationComponent`:** visionOS only. **Why not RealityKit hit tests:** our own ray cast gives the exact triangle for lay flat and runs in unit tests.

## Camera (shared with SlicerKit's G-code preview)
`OrbitCamera`: `target`, `yaw` (about +Z; 0 looks from the front), `pitch`, `distance`, 40° vertical field of view.
- **Home:** the bed's center a quarter of the way up, yaw 0, pitch 30°, the whole volume in view with a 10 % margin, fitted to the visible part of the canvas (above the phone's sheet). The camera refits when the canvas resizes until you move it.
- **Limits:** pitch −85° to 89°; distance 20 mm to 4 × home. Never any roll.
- **Rates:** orbit 0.4° per point (the model follows the finger: drag down tilts its top toward you); pan keeps the point under the fingers under them; zoom dollies, 1.15× per wheel notch or ⌘±; ⌥ arrows orbit 15°; reset animates over 0.3 s (instant with Reduce Motion).

## Input
- **One finger** (or the primary mouse button): a drag starting on a handle drives it; on the selected object, moves it across the bed; anywhere else, orbits. What a drag grabbed is decided from where the finger came down (a pan only begins after ~10 pt, which is already off a small object). Handles have 44 pt targets, but a touch on the object's surface wins over a handle behind it.
- **Long press** (0.35 s, with a haptic): picks up any object and drags it.
- **Pencil:** always grabs objects and handles, with fine snapping, so fingers can orbit at the same time; double-tap or squeeze cycles move, rotate, scale.
- **Two fingers:** pan; pinch zooms. **Two-finger tap** undoes, **three-finger tap** redoes. **Double-tap empty space** resets the view.
- **Pointer:** right or middle drag pans; the wheel zooms; trackpad two-finger scroll pans; ⇧ while dragging turns snapping off.
- **Keyboard** (canvas focused): M, R, S tools; F lay on face; arrows nudge 1 mm; ⌥ arrows orbit; ⇧ arrows pan; Esc cancels or deselects; ⌫ deletes. **Menu bar:** Undo/Redo, Add Model (⌘O), Slice (⌘R), Arrange (⇧⌘A), Lay Flat, Center, Duplicate (⌘D), Reset View (⌘0), Zoom In/Out.

## Gizmos and snapping
- Move: X and Y arrows that start outside the object (objects always rest on the bed, so there's no Z arrow). Rotate: three rings around the object, about world axes. Scale: arrows along the object's own axes and a uniform knob off its front-right-top corner. Everything except moves drops the object back onto the bed.
- Snapping counts from where a drag started: fingers 1 mm, 15°, 5 %; Pencil 0.1 mm, 1°, 1 %; off with ⇧ or the toggle. Typed values never snap. The current value shows above the canvas while dragging.
- Lay flat: *Automatic* picks the largest face the object can rest on (triangles grouped by normal; a face counts only if no vertex lies beyond its plane). *Lay on face* shows those faces as white planes; a tap highlights one; a second tap or *Lay Flat* applies it.

## Accessibility
The canvas is one VoiceOver element: "Plate", with a summary (how many objects, the selected one's size, whether it's outside the volume) and actions: select next object, rotate 90°, lay flat, center, reset view. Every floating control has a label; the inspector and list are standard controls. Previews and snapshots include a large accessibility text size.

## Tests
- `swift test --disable-sandbox` in `Packages/ModelViewer`: importers (fixtures in `Tests/ModelViewerTests/Fixtures`), plate operations, snapping, history, camera, picking, gizmo drags, and the touch-precedence rules.
- App tests (`App/Tests`): the arrangement per window size; the Workspace model (slicing blocked until models fit and profiles load; the stand-in slice; stale results; import errors); `SlicingTests` (profile matching, `slice.json` and `hardware.md` saved into the iteration, the check blocking Print, staleness after a settings change, objects placed relative to the bed's center, common settings in SlicerKit's names, layer heights by nozzle, the guard's limits and a cold-extrusion failure, with `FakeSlicer`); `EngineSmokeTests` (the real engine slices the 20 mm cube, the guard passes it and the preview reads it; two cubes at 0.28 mm and 40 % infill come back with the right layer count and object labels); **snapshots** of the Workspace at compact, compact height, medium, expanded, and large, compact at an accessibility text size, and sliced at compact and expanded (`App/Tests/Snapshots/`, recorded on first run). The canvas is a placeholder in snapshots (RealityKit doesn't draw offscreen).

## What draws the plate
RealityKit (`CanvasScene`), or ViewportKit's wgpu renderer (`WGPUCanvasScene` in a `RenderSurface`, forge D-56) when Settings › Developer › Plate renderer picks it. Both draw from the same `PlateEditor` under the same `CanvasInput`, so gestures, picking, the gizmo's hit areas, snapping, the keyboard and VoiceOver don't depend on the renderer. wgpu draws in plate millimetres, Z-up, with no axis change, and only when something changed (up to 120 Hz). The app links the renderer once, through ViewportKit's `ViewportKitRender`, which SlicerKit's G-code preview uses too. What to check on a device before wgpu becomes the default: [`plate-wgpu-device-gate.md`](plate-wgpu-device-gate.md).

## Needs a real device
Pencil (precision, hover, double-tap and squeeze), trackpad pinch and scroll feel, frame rate with large meshes (hundreds of thousands of triangles), Stage Manager resizing, and how long the Workspace takes to open (1–3 s in the simulator, mostly RealityView setup).

## Next
- Per-pixel darkening of the part outside the volume (a custom material); hover highlights with a pointer or Pencil.
- Per-profile hashes in `slice.json` once SlicerKit reports them (it has one hash of the resolved configuration); the guard's material temperature ranges from the filament profile; more of the engine's settings from `engine.settingsSchema` behind the common ones.
- Preview mode under the plate canvas's camera (`GCodePreview` has its own camera today); object labels and exclude-object from the preview.
- A Licenses screen with each engine package's `NOTICE.md` (CLAUDE.md), now that the app links OrcaSlicer.
- Saving plates into the project (`forge.json`) and mesh repair (Manifold, D-23 checked when it lands).
