# The Workspace: Prepare mode and the plate canvas

_Status: first version built (forge-ios#12), 2026-12-10. The design is forge `docs/ui-design.md` ("The Workspace", "The 3D canvas, the same everywhere"); the review behind the controls is forge `docs/research/ux-landscape.md` ("Plate canvas: what Forge takes"). This page records how it's built and the numbers it uses._

## What's there
- **Prepare mode:** import STL, 3MF, and OBJ (Files picker, drag and drop, a model file in Projects, or a 20 mm test cube); move, rotate, and scale with gizmos or exact numbers; lay flat (automatic, or pick a face); center; arrange; duplicate; delete; undo and redo; a fit check against the Ender 3 Pro's 235 × 235 × 250 mm volume; **Slice** through a stand-in slicer.
- **Preview mode:** shown but disabled until SlicerKit's `GCodePreview` lands in `ModelViewer`.
- **Entry points:** Create › *Import a model* / *Start with a test cube*; tapping a model file in a project. Each opens a full-screen Workspace with its own `WorkspaceModel`, so each iPad window has its own (D-25).

## Layout by window size (D-25)
`WorkspaceArrangement` decides from the window's size, never the device:

| Window | Arrangement |
|---|---|
| Compact width | Canvas full screen; the inspector (Slice first, then printer and profiles, objects, the selected object's numbers) in a bottom sheet with detents 150 pt / medium / large; the canvas stays usable up to the medium detent |
| Compact height (phone landscape) | Canvas, with the inspector as a 320 pt side panel that the toolbar shows and hides |
| Medium | `NavigationSplitView` (object list, collapsed at first) + canvas + `.inspector` |
| Expanded, large | The same with the object list shown |

The Workspace draws nothing until it has measured its window, so a phone layout never flashes up in an iPad window. Changing class keeps everything (selection, camera, edits, slice): it all lives in `WorkspaceModel` and its `PlateEditor`.

## Packages and seams
- **`ModelViewer`** (`Packages/ModelViewer`, AGPL-3.0, Apple-only):
  - Geometry with no RealityKit, tested with `swift test`: `TriangleMesh`; `MeshImport` (STL binary and ASCII, OBJ, 3MF with units, build-item transforms, components, and the Production extension's `p:path`, through a small ZIP reader on Apple's Compression; all written from scratch); `Plate`, `PlateObject`, `ObjectTransform`, `MachineDefinition`; plate operations (drop to bed, center, lay flat, automatic lay flat, free-spot placement, arrange); `Snapping`; `PlateHistory`; ray picking; gizmo layout, hit tests, and drag solvers; `PlateEditor`, the `@Observable` state the canvas, list, and inspector share.
  - `OrbitCamera` (MPL-2.0, Foundation and simd only) so SlicerKit's GCodeKitUI can use the same camera.
  - The canvas (`#if os(iOS)`): `PlateCanvas` (a `RealityView` plus our own input layer), `CanvasScene` (entities), `CanvasInput` (UIKit gesture recognizers), `PlateCanvasControls`.
- **App** (`App/Sources/Workspace`): `WorkspaceModel`, `WorkspaceView`, `ObjectList`, `PrepareInspector`, menu-bar commands, previews.
- **Slicing seam:** `PlateSlicing` (name, version, profile names, `slice(_:) -> AsyncThrowingStream<SliceEvent, Error>`). `StandInSlicer` walks through the stages and gives rough numbers from the volume, labelled as placeholders. After G1 an adapter around SlicerKit's `SlicingSession` conforms and the screen doesn't change. Nothing here names a slicer setting.

## Rendering (RealityKit)
- One root entity holds everything in printer millimeters, Z-up (D-15): `scale = 0.001`, rotated −90° about X. The G-code preview uses the same root.
- Objects are flat-shaded meshes built off the main actor (`MeshDescriptor`, three corners per triangle) and shared between undo steps. The bed is a 2 mm slab with a 10 mm grid (50 mm major lines); the build volume is drawn as edges.
- The canvas is always dark, like desktop slicers, so its colors are fixed rather than dynamic.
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
- App tests (`App/Tests`): the arrangement per window size; the Workspace model (slicing blocked until models fit; the stand-in slice; stale results; import errors); **snapshots** of the Workspace at compact, compact height, medium, expanded, and large, plus compact at an accessibility text size (`App/Tests/Snapshots/`, recorded on first run). The canvas is a placeholder in snapshots (RealityKit doesn't draw offscreen).

## Needs a real device
Pencil (precision, hover, double-tap and squeeze), trackpad pinch and scroll feel, frame rate with large meshes (hundreds of thousands of triangles), Stage Manager resizing, and how long the Workspace takes to open (1–3 s in the simulator, mostly RealityView setup).

## Next
- Per-pixel darkening of the part outside the volume (a custom material); hover highlights with a pointer or Pencil.
- Preview mode with GCodeKitUI's `GCodePreview` under the same root and camera.
- The real slicer behind `PlateSlicing` after G1; profiles from the engine.
- Saving plates into the project (`forge.json`) and mesh repair (Manifold, D-23 checked when it lands).
