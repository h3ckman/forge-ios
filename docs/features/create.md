# Create: two goals, typed or seen through the camera

_Status: two goals, the camera page first ([forge-ios#175](https://github.com/h3ckman/forge-ios/issues/175)), and the typing page built (forge D-45 update, [forge-ios#144](https://github.com/h3ckman/forge-ios/issues/144)), 2026-12-12; Scan's photo mode and depth with photos ([forge-ios#184](https://github.com/h3ckman/forge-ios/issues/184)), 2026-12-13; depth over Part's camera ([forge-ios#181](https://github.com/h3ckman/forge-ios/issues/181)), 2026-12-13; first version [forge-ios#17](https://github.com/h3ckman/forge-ios/issues/17), 2026-12-10. Shared plan in `forge`: `docs/decisions/D-45-create-camera-first-fused-capture.md`, `docs/scanning.md`, `docs/design-pipeline.md`. UX review: forge `docs/research/ux-landscape.md`, "Create: camera first". Build plan: [`plans/done/navigation-build.md`](../plans/done/navigation-build.md) (session C); reasons: [`plans/done/navigation-rework.md`](../plans/done/navigation-rework.md) §5 and §8; mockups: [`mockups/navigation-rework/`](../mockups/navigation-rework/README.md), round 3 Flows 4 and 5._

Create makes a part to fit, or a copy of an object's shape. A part can start from words, a few numbers, photos, a LiDAR measurement, an Object Capture walk-around, or AI's suggestions, in any combination, and every dimension shows where its number came from. It has two pages that share one capture: **the typing page**, with no camera, and **the camera page**.

## Still to come
- **Depth you can see** (session E, [`plans/create-camera.md`](../plans/create-camera.md)): Camera Control's click and lens picker are built (*Camera Control* below) and wait for device check D3. Depth kept with photos, Scan's lenses and macro, and the warm-phone hint are built (*Scan's photo mode* below) and wait for device checks D1, D6 and D7; the mesh, the object in focus and tap to focus in Part are built (*Depth over the camera* below) and wait for D2, D4 and D5.
- **More parts:** Make It builds four shapes on the device today (*Making a part* below). Hooks, brackets, cable clips and knobs need holes and curves, so they wait for the generator core on Manifold (forge D-61). AI choosing the shape and filling it in (D-51) comes after that.

## Two goals, Part · Scan (D-45 update, 2026-12-12)
| Goal | Ends in | Inputs, all optional | Capture bar |
|---|---|---|---|
| **Part** (default) | a part made to fit: a template with dimensions | the description, LiDAR measurements, typed numbers, reference photos, AI | *Import* · *Measure* · shutter (a photo, **+** while measuring) · *Type a number* · *Questions* |
| **Scan** | a copy of the shape: a mesh, repaired, sized | photos taken or imported, the guided walk-around, one measurement for size | *Import* · *Measure* · shutter · *Photos* (the last photo as its face; Photos, hold for Files) · *Walk around* (with Object Capture) |

The five modes before (Measure, Scan, Describe, Hybrid, Custom) map onto these: Scan stays Scan, the other four were all ways to make a part. `capture.json` records the goal (`goal`); captures saved with a mode read it as its goal and are written back with `goal` (`CaptureGoal(legacyMode:)` in `ProjectFormat`; schema [`spec/capture.schema.json`](../../spec/capture.schema.json)). Describe's guided questions stay, as *Questions* in Part's capture bar and *Answer a few questions* in the panel. *Import* opens Files for a model; held, it offers *New Plate* and *Test Cube*, as the typing page's ＋ does ([#175](https://github.com/h3ckman/forge-ios/issues/175) brought these back to the camera page after #162 left them off).

**AI, per capture:** one *Off · Help · Lead* for the whole capture, whatever the goal (Help unless the person picks another), capped by the **tier**: no AI → Off; on-device AI (Apple's model) → up to Help; cloud AI (opt-in) → Lead. Steps above the tier show disabled with what they need. The tier comes from Settings › AI (`AIServices.tier`, [`ai.md`](ai.md)). The level is in the panel's *AI* section and, on the typing page, a small *AI* menu beside *Suggest values*. AI shows where it acts: the *Suggest values* button and the AI mark on values, never a chip over the camera.

**AI is always labelled:** a reading AI produced or changed carries `ai: true` in `capture.json` and an **AI** mark beside its source badge ("6.0 mm, AI-inferred, Apple on device"; "41.0 mm, LiDAR ±2 mm, AI-corrected"). AI-touched readings rank below anything measured by the person or a sensor. The capture also records its goal and AI level.

## Which page opens
Create opens on **the camera page** (Alex, 2026-12-12, [#175](https://github.com/h3ckman/forge-ios/issues/175): Create is camera first; the typing page first, tried in #162, felt like a regression), so the first visit asks for camera access. After that Create opens the way it was last left, so someone who only types stays on the typing page, where the camera isn't created or started (D-36) (`CreatePage.lastShown`, `create.page` in the app's defaults). *Camera* in the typing page's toolbar switches to the camera page and *Type* on the camera page switches back, keeping everything: one `CaptureSession` lives in `CreateView` across both.

## The typing page
```
iPhone                                    iPad (two columns)
┌──────────────────────────────┐          ┌──────────────────────────┬─────────────────────────┐
│          [📷 Camera] [＋] [⚙︎] │          │ Create                   │   [📷 Camera] [＋] [⚙︎]  │
│ Create                       │          │ ┌──────────────────────┐ │ Dimensions that matter  │
│ ┌──────────────────────────┐ │          │ │ hook for a 20 mm rail│ │  Rail diameter  20.0 mm │
│ │ What do you want to make?│ │          │ └──────────────────────┘ │  ✓ measured             │
│ └──────────────────────────┘ │          │ Measure it with the camera│  Hook depth       — mm │
│ Hook · Bracket · Box with a lid          │                          │ [✦ Suggest values AI]   │
│ 📷 Or point the camera at the part…     │                          │ [ Make It ]  [ Save ]   │
│ [ Make It ]  [ Save ]        │          └──────────────────────────┴─────────────────────────┘
└──────────────────────────────┘
```
A normal page that follows the system appearance (`TypingPage`): a large *What do you want to make?* field with starter chips while it's empty (one per shape Make It builds: "Spacer", "Holder", "Box with a lid", "Replacement part"; they wrap, never cut off), and a link to the camera. Once there's a description, **Dimensions that matter**: the capture's dimensions, then the ones still wanted for this kind of part (hole diameter, size of what it holds, screw spacing, thickness it mounts on, inside width, then overall width, depth and height, picked from the description's words; the on-device model takes over this choice later, D-09). Each is **typed in place** in millimeters with its source badge under it; a typed number becomes the person's own reading, which outranks every other source, and leaving a field unchanged adds nothing. **Suggest values** (with the AI mark) shows when AI is on and ready; the values it brings in land in their rows marked AI-inferred with the model's name, each with **keep** (✓) and **clear** (✕) until decided. Photos already taken show below. At the bottom **Make It** (the primary action; for now it builds a model once a scan has enough, and says why it can't otherwise) and **Save**. On regular widths from medium up the page is two columns: the description left, dimensions and actions right.

The toolbar: *Camera* (labelled), **＋** (*New Plate*, *Import a File*, *Test Cube*, each opening the Workspace) and Settings.

## The camera page
```
iPhone, aiming (Part)                     Measuring                     Full screen
┌──────────────────────────────┐          ┌──────────────────────────┐  ┌──────────────────────────┐
│ [⌨ Type]          [⤢] [Save] │          │ [↶ Undo]          [Done] │  │                     [⤡]  │
│        [Move closer · 62 cm] │          │     [Now the other end]  │  │                          │
│                              │          │                          │  │                          │
│          live camera         │          │            ⊕             │  │        live camera       │
│                              │          │                          │  │                          │
│ [ Describe the part       ☰] │          │                          │  │                          │
│        ( Part | Scan )       │          │                          │  │                          │
│ Import Measure ◯ Type a number Questions│            ⊕             │  │            ◯             │
│ Discover Create Library …    │          │ Discover Create Library …│  │                          │
└──────────────────────────────┘          └──────────────────────────┘  └──────────────────────────┘
```
Always dark, whatever the system appearance. Four rows at the bottom: **the describe field**, **Part · Scan**, a segmented control in a glass capsule as the modes had before the two goals (Alex chose it over round 3's plain words, [#175](https://github.com/h3ckman/forge-ios/issues/175); swiping across the camera also switches), **the capture bar** (two tools each side of the shutter, per goal above; on a phone on its side a column of icons), and **the tab bar**. The current-print bar hides here (`.hidesPrintBar()`, from the tab bar work). At the top, drawn over the camera instead of a navigation bar: **Type**, **full screen** and **Save** (the page's one Save). In Scan, once there are photos, a line above the field counts them ("23 photos · enough to try") with *Make a Model* once there's enough.

- **Camera** (`CaptureKit.LiveCamera`): ARKit with scene depth on LiDAR devices; AVFoundation preview and full-resolution photos otherwise; a placeholder in the Simulator, without a camera, or with camera access off. Describing, typing measurements and importing work in every case (D-36). It runs only while the camera page shows. The page draws at once over a plain placeholder with all its controls; the camera asks for access first, so the permission alert comes over a finished page, and builds the preview only once access is granted. The first start then waits for the tab switch to finish (`LiveCamera.settle`) before the engine builds its view on the main thread (RealityKit's `ARView` takes about a second the first time), and the camera fades in ([#230](https://github.com/h3ckman/forge-ios/issues/230)). *Don't Allow* leaves the same page with *Camera access is off* and its link to Settings. Underneath, one engine at a time (see *Camera engines* below).
- **One hint at a time**, under the top row: what to do while measuring, else the most important of more light, move closer or back, hold steady, more sides. The LiDAR distance shows only inside a hint about distance ("Move closer · 62 cm").
- **The describe field** is a real text field (forge-ios#122, [#126](https://github.com/h3ckman/forge-ios/pull/126)): a tap types in place; the camera dims, the goals and capture bar step aside until the keyboard goes, the dimensions that matter show as chips above the field (a tap adds that one), and Return means done. The button at its end opens the panel.
- **Full screen** hides everything but the camera and the shutter: the top row, the field, the goals, the tools, the tab bar, the status bar and the panel. The small button, or a tap on the camera, restores.
- **Measuring** (*Measure*): only the reticle, the instruction, **+** and *Done*; *Undo* takes back the first point, else the last measurement. *Done* stops measuring.
- **A phone on its side** (compact height, round 3's 5.9): the describe field moves to the top beside *Type*, so nothing collides with the keyboard or the tab bar; the tools stand on the trailing edge, *Type a number* above, the goals stacked beside the shutter, *Measure* below. The tab bar stays; only full screen hides it.
- **The panel** (`CaptureDetails`), titled with the description ("New Part" before there is one) and closing with *Done*: the description with starter chips, the goal's section (*Answer a few questions* for Part, the Scan tips and *Add photos* for Scan), dimensions with their badges, *Still wanted* rows to type values straight in, photos, and *AI*. `.inspector`: a column on expanded and large windows (open by default there); a plain sheet on narrow ones, which presents the sheets it opens itself (the inspector's own sheet stopped reopening after a swipe, #122). The keyboard of the column's fields doesn't move the camera's controls. Every sheet over the camera has an opaque dark background; over the typing page they follow the system.

## Camera engines and recorded frames
_Built for [forge-ios#148](https://github.com/h3ckman/forge-ios/issues/148) (E0 of [`plans/create-camera.md`](../plans/create-camera.md)), 2026-12-12._

`LiveCamera` is a front over one `CameraEngine` at a time, picked by the **goal and the device** (`CameraEngineKind.for(goal:hardware:)`):

| Goal | With LiDAR | Without LiDAR |
|---|---|---|
| `part` (the default, today's behaviour) | `ARCamera` (ARKit, backend `.lidar`) | `PhotoCamera` (AVFoundation, `.camera`) |
| `scan` | `PhotoCamera` | `PhotoCamera` |
| `walkAround` | Object Capture: the live camera stops while the walk-around flow runs it | `PhotoCamera` (photos by hand) |

`LiveCamera(goal:)` or `setGoal(_:)` chooses; a switch stops the running engine and waits until it lets go of the camera before the next starts (starts, stops and switches run one after another), and coverage and the photo count carry over. The preview swaps its view with the engine. `currentEngine` gives the engine itself for what only it does (ARKit's frames); `photoControls` the lens choice (Scan's photo mode, below). The API the Create screen uses is unchanged.

**Without a camera:** `FakeCameraEngine` plays `CameraFrame`s (image, depth with confidence, intrinsics, pose, time) and measures with the same unprojection as ARKit (`Measuring.unproject`). `SyntheticFrames.orbit()` makes them in code: an 84 × 78 × 45 mm box on a checked table, the camera circling it. Tests and previews use `LiveCamera(engine: FakeCameraEngine())`; the Simulator has no camera.

**Recorded frames** (format [`spec/camera-frames.schema.json`](../../spec/camera-frames.schema.json)): a folder with `recording.json` (per frame: time, image size, intrinsics, pose, file names) and `frames/`: the image as HEIC (sensor orientation, no metadata), depth as a 16-bit PNG in tenths of a millimeter, confidence as an 8-bit PNG. `FrameRecording(contentsOf:)` reads one for the fake engine; `FrameRecordingWriter` writes one.

**Recording your own parts (debug builds, a LiDAR iPhone or iPad):**
1. Build and run the Debug configuration from Xcode on the device.
2. Settings (the toolbar button) › Developer › **Record Camera Frames**. Allow the camera.
3. Pick 10, 30 or 60 seconds, point at the part on a table, tap **Record**, and move slowly round it at 20–40 cm. Ten frames a second; *Stop* ends early and keeps what's recorded.
4. The recording lands in *Files › On My iPhone › Thingforge › Frame Recordings › <date and time>*. Hand it over with **Share** (AirDrop the folder), or in Files long-press the folder › *Compress* and AirDrop the zip, or copy it from Finder with the phone connected (*Files* tab › Thingforge). Note each part's caliper sizes alongside.

Recordings go in the repo like the round-2 photos, metadata already stripped; until there are some, the fake engine runs on synthetic frames.

## Scan's photo mode, depth with photos, and the warm phone
_Built for [forge-ios#184](https://github.com/h3ckman/forge-ios/issues/184) (session E-Photo of [`plans/create-camera.md`](../plans/create-camera.md): E3, E4, E8's pressure and low light), 2026-12-13._

**The goal picks the engine:** changing Part · Scan calls `LiveCamera.setGoal`, so on a LiDAR phone Scan runs AVFoundation and Part ARKit; the preview fades to black over the swap (about half a second; D6). **Measure in Scan** fades over to Part's camera (ARKit) while measuring and back after *Done* (`LiveCamera.setMeasuring`), because AVFoundation has no world tracking: two LiDAR points taken while the phone moves would be wrong. Decided overnight 2026-12-13, for Alex to confirm (the other options are in #184's description). Without LiDAR, Measure types a number.

**Lenses (`PhotoCamera`, AVFoundation, goal Scan):** a segmented picker above Scan's photo line, *Macro · 1× · 2× · 5×*, as the phone has them (`PhotoLensHardware.lenses` from `virtualDeviceSwitchOverVideoZoomFactors`: the telephoto shows its own factor, 3× or 5×; Macro only with an ultra-wide; one camera, no row). The state is `PhotoControls` (`camera.photoControls`), which Camera Control's lens picker (E5) shares. Each lens is a setup (`PhotoLensHardware.setup(for:)`):

| Lens | LiDAR phone | Other phones |
|---|---|---|
| 1× | `builtInLiDARDepthCamera`, depth in every photo; closer than the wide lens focuses, it hands over to the virtual camera for macro and comes back once that's been on the wide lens 1.5 s (`AutoMacro`) | the virtual camera, switching by itself (macro close up) |
| Macro, 2×, 5× | the virtual triple camera, `primaryConstituentDeviceSwitchingBehavior = .auto`, no depth | the same |

A **Macro** badge shows beside it while the ultra-wide is the active lens (`isMacroActive`). **Tap** the camera to focus and expose there (a yellow square that fades); **long-press** locks both for a series ("AE/AF Lock"); the next tap unlocks. While measuring, a tap still places a point. `LiveCamera.focus(at:lock:)` asks the running engine and the square shows only when it could; Part's (ARKit's) focus is behind a developer switch (*Depth over the camera*).

**Depth kept with photos** ([`spec/capture.schema.json`](../../spec/capture.schema.json) › `photos[].depth`):
- **Scan:** the LiDAR camera's HEICs carry their depth map inside (auxiliary depth data, as Object Capture's images do), so `PhotogrammetrySession` gets real scale from photos by hand. The capture records `"depth": {"embedded": true}` only when the file really carries it (`PhotoDepth.embeddedDepthSize(in:)`).
- **Part:** ARKit's still (`EnginePhoto.depth`, from `LiveCamera.takePhotoWithDepth()`; `CaptureSession.addPhoto(_:)` writes the files) (`captureHighResolutionFrame`, at `recommendedVideoFormatForHighResolutionFrameCapturing`) keeps its scene depth as `depth/photo-NNN.png` (16-bit grayscale, millimeters, 0 = none, sensor orientation) and `depth/photo-NNN.json` (intrinsics for the camera image, pose, the photo's EXIF orientation, and `sameFrame`: false when the still came without depth and the latest regular frame's was kept; device check D1). Example: [`spec/examples/photo-depth-intrinsics.json`](../../spec/examples/photo-depth-intrinsics.json).
- The files sit in `depth/`, not beside the photo in `photos/` as the plan first said: `PhotogrammetrySession` reads `photos/` whole as images, and a mixed build links its files one by one.
- `ScanReading` can use the depth later.

**Pressure and low light (E8):** `PhotoCamera` watches `AVCaptureDevice.systemPressureState` (with iOS 27's battery stress); `ARCamera` reads `ProcessInfo.thermalState`. Both reach `CaptureConditions.pressure` (`CameraPressure`); from *serious* up the hint pill says "Phone is warm: depth may be less accurate" before any other hint, or "Battery is low: the camera may slow down" when the battery alone is the cause. Part's mesh goes off first when it's elevated (*Depth over the camera*). Every connection that supports it gets iOS 27's low-light video noise reduction (`automaticallyEnablesLowLightVideoNoiseReduction`).

**Device checks (Alex):**
- **D1:** in Part, take a photo and open the saved capture: `depth/photo-001.json`'s `sameFrame` says whether the high-resolution still carried depth.
- **D6:** switch Part ↔ Scan a few times, and in Scan tap Measure then *Done*. Each should fade to black and back in about half a second, with no flash of the old camera; switch Scan 1× ↔ 2× too, which changes device without a fade (time it).
- **D7:** in Scan at 1×, move from 40 cm to 8 cm from a small part. The *Macro* badge should come on (the phone hands over), go off when you move back, and the next photo at 30 cm should carry depth (`"embedded": true`). Then make a model from 20+ such photos and compare its size with the calipers.

## Depth over the camera (Part)
_Built for [forge-ios#181](https://github.com/h3ckman/forge-ios/issues/181) (E-AR of [`plans/create-camera.md`](../plans/create-camera.md): E1, E2, E6, E8's rotation), 2026-12-12; waits for device checks D2, D4, D5._

On a LiDAR device, Part's ARKit camera (`ARCamera`) shows what it sees in depth. Off while measuring and in Scan.

- **The mesh** (E1): ARKit's scene reconstruction (`sceneReconstruction = .mesh`) drawn in the `ARView` as a light white wireframe: what's been seen gets lines, the object in focus gets dots only (so its outline and box read first), and nothing shows where nothing's been seen. Lines fade in three distance bands (to 0.6 m, 1.2 m, 2.5 m; nothing beyond), and only faces turned towards the camera draw, so the far side of things doesn't show through. `DepthOverlayLines` decides the lines and dots (portable, tested); `DepthOverlayRenderer` builds one RealityKit `LowLevelMesh` per anchor and band off the main actor, when ARKit updates the anchor, the camera has moved 15 cm or the object in focus has changed. In full screen the mesh goes if the frame rate stays under 30 fps for a second (`FrameRateGate`), and comes back above 40. It also goes whenever the phone is warm (`CameraPressure.isElevated`, *serious* and up), the first work shed so tracking and depth keep what they can.
- **The object in focus** (E2): about five times a second, Vision's subject mask (`VNGenerateForegroundInstanceMaskRequest`) on the frame's camera image finds the objects; the one under the last focus (else the middle of the view, else the biggest) is in focus. Its LiDAR depth inside the mask, unprojected as `Measuring.unproject` does, gives its points; the depth just around its footprint gives the surface it stands on. `ObjectBox.fit` puts an upright box round the points (the turn with the smallest footprint, strays more than 2 cm apart dropped, width the longer side). Points from the last eight frames of the same object are pooled, so moving round it fills in sides one view can't see; sizes are smoothed. `ObjectInFocusTracker` holds the result; the camera page draws the outline, the box with corner dots and hidden edges dashed, and under it the size line, "≈ 84 × 45 × 78 mm · LiDAR ±9" (width × depth × height), with the measuring tolerance rule. A tap on another object moves the focus to it.
- ***Use*** adds Width, Depth and Height (the overall-size prompts) as three LiDAR readings through `CaptureSession.add`. Like every LiDAR reading they rank below anything typed, and a reading too uncertain to use is marked as it always is (anything under about 25 mm).
- **Tap to focus** (E6), behind Settings › Developer › *Tap to Focus in Part* until device check D4: a tap (not measuring) also focuses the lens there through `ARWorldTrackingConfiguration.configurableCaptureDeviceForPrimaryCamera`, focus only (Apple warns that exposure changes hurt tracking), with the same yellow square as Scan; a long press holds focus there (focus only, no exposure lock). One tap handler serves both goals: in Part it also moves the object in focus.
- **Upright photos** (E8): Part's photos take their orientation from iOS 27's `ARSession.viewRotationAngle` (`CameraRotation`), which follows the system's rotation; screen points map through `displayTransform(viewRotationAngle:viewportSize:)`.
- **Budget:** `ARCamera.overlayBudget` keeps the main actor's time per frame against 4 ms, `frameRate` the frames per second; every five seconds both go to the log (subsystem `CaptureKit`, category `DepthOverlay`, with the mesh's state and the thermal state), which Console.app shows with the phone connected. Previews and snapshots run on synthetic frames (`DepthOverlayPreviewHost`).

**Device checks (Alex):**
- **D2** (mesh, mask and measuring together, 5 minutes): the `DepthOverlay` log lines show 30 fps or more, overlay under 4 ms, thermal state 0–1 (nominal or fair); the mesh stays light and doesn't hide the object; the box follows the part within a moment of moving the phone.
- **D4** (tap to focus on): after a tap, the image sharpens where tapped and the mesh and box don't jump or drift (tracking holds); if tracking drops to limited after taps, it stays off.
- **D5** (5 parts, 20–150 mm, against calipers): each size within its shown tolerance; note the error per part and distance, to tune the tolerance and decide when *Use* is offered.

## Camera Control
_Built for [forge-ios#182](https://github.com/h3ckman/forge-ios/issues/182) (E5 of [`plans/create-camera.md`](../plans/create-camera.md)), 2026-12-13; waits for device check D3._

- **The click** (Camera Control's press, or a volume button) does what the on-screen shutter does: takes the photo, or adds a point in the middle of the view while measuring. It acts when the button comes back up, and does nothing while the camera isn't running or something covers it (a sheet, an alert, a picker, the keyboard, the panel as a sheet, Object Capture). The rule is `CameraClick.action` in CaptureKit, and `LiveCamera.clickAction` for the engine running. The page's hook is `cameraClicks` (`App/Sources/Create/CameraClicks.swift`): it passes each `onCameraCaptureEvent` phase to the rule, with `isEnabled: camera.listensForClicks()`, and logs each click (category `camera`) for D3.
- **Under ARKit** (Part on a LiDAR phone), whether the system delivers clicks is device check **D3**: the interaction is made for an `AVCaptureSession` the app runs, and ARKit runs its own. `CameraClick.arKitDelivery` holds the answer. `.untested` (now): the page listens, and if nothing arrives the on-screen shutter still works. `.delivered`: the same, confirmed. `.notDelivered`: the page stops listening, so the volume buttons keep the volume and Part's shutter is on screen only. Under Object Capture and without a camera the page never listens.
- **The slides** (AVFoundation only, so Scan's photos and phones without LiDAR): a lens picker, *Macro · 1× · 2× · 5×* as the device has them, and the system zoom slider. `PhotoCamera` adds them through its `CaptureControls` (the default `configureControls`) each time the capture device is chosen (on LiDAR phones it changes with the lens), setting the controls delegate first, and once more after the first start, when the lenses are known. Turning the picker selects through `PhotoControls.select`, the same call as the on-screen choice; `update(lensTitles:selected:)` moves the picker back. The words come from the app (`CameraControlWords`, set at launch). ARKit's session has no controls, so Part gets the click only.
- **Not yet:** opening Create from Camera Control or the Lock Screen (a `LockedCameraCapture` extension), later and with its own issue.

**Device check D3** (Alex, on a LiDAR iPhone with Camera Control, with a debug build):
1. Open Create's camera in Part and press Camera Control fully: a photo is taken (the count goes up).
2. Start *Measure* and press it: a point is added at the reticle.
3. Press a volume button: the same happens, and the volume doesn't change.
4. Switch to Scan and repeat step 1. Then rest a finger on the button: the lens picker and zoom slider appear, and turning the picker changes the lens on screen too (once E-Photo's lenses are wired).

Each click logs a line like "Camera click ended with arKit: takePhoto". If steps 1–3 do nothing under ARKit and no log line appears, set `arKitDelivery` to `.notDelivered`.

## Measuring
Like Apple's Measure: *Measure* in Part's capture bar shows a reticle in the middle and the shutter turns into **+**; tapping the view also places a point. Two points make a length. Each point is the LiDAR depth under it unprojected with the camera's intrinsics (`Measuring.unproject`), so the number comes from depth, not from plane estimates. Without LiDAR, Measure opens the typed entry and says why: Forge doesn't offer a number it can't stand behind.

**Tolerance:** ±(5 mm + 1 % of the distance from the camera), doubled when either point's depth confidence isn't high, rounded up to whole millimeters. Deliberately wide (published tests of phone LiDAR find about a centimeter of error at arm's length); forge spike S2 replaces it with measured figures.

**Too uncertain to use:** a sensor reading whose tolerance is more than a fifth of its value (`Measuring.maximumRelativeTolerance`) can't tell a fit from a miss: 23.7 mm ±10 mm (the first device test) says little more than "two or three centimeters". With a 5 mm floor, LiDAR can't measure anything under about 25 mm usefully at any distance. Naming such a measurement says so in plain words and offers a field for the calipers' value; the reading is kept but marked orange with "Too uncertain to use", and its dimension stays under *Still wanted*.

## Fused dimensions (the data model)
`ProjectFormat` (portable, MPL-2.0): a `CaptureRecord` holds the description, photos, the Object Capture images folder, and `PartDimension`s. Each dimension keeps every `DimensionReading` (value in mm, `source`: typed, LiDAR, scan or AI-inferred, ± tolerance, time, and an `ai` flag). The one used (`best`):
1. the person's own measurement, their latest if there are several (a second value is a correction);
2. otherwise the sensor reading with the smallest tolerance;
3. otherwise an inferred or AI-touched value.

Shown as the value plus a badge: "measured" (green), "LiDAR ±8 mm" (blue), "AI-inferred" (purple, once AI exists); weaker readings stay listed underneath ("Also 27.0 mm, LiDAR ±9 mm"). Schema and example: [`spec/capture.schema.json`](../../spec/capture.schema.json).

## Making a part ([forge-ios#227](https://github.com/h3ckman/forge-ios/issues/227))
**Make It** is the way forward for both goals. For Part it leads the typing page (full width) and the camera page's top row.
- **The shape:** *Make it as* on the typing page is a menu of **Spacer**, **Round holder**, **Box with a lid** and **Block**. The description's words pick one until the person chooses (`PartShape.matching`: "spacer", "washer", "box", "holder", "replacement"…), and each starter chip names one of them.
- **The sizes:** the dimensions that matter are the shape's own (a spacer's outside diameter, hole diameter and height; a box's inside width, depth and height). The camera's *Use* (width, depth, height) stands in for any of them, less the walls where the shape needs an inside size.
- **What's missing:** when the part can't be made yet, a line under Make It says why ("Add the hole diameter to make the spacer."). On the camera page, Make It then opens the typing page.
- **Building it:** each shape is one of the generators in Sampo3D's geometry core (forge D-61): Spacer, Round Holder, Box with Lid and Block. `PartPlan` turns the sizes into the generator's values and asks the core's `Generators.check` whether they make a part; its errors say what to change in the person's units ("Make it at least 3 mm tall, so there's room inside above its floor."), from `GeneratorFindingMessage`. `Generators.build` makes it, with the generators' own 2 mm walls and floors and 0.3 mm clearance where parts fit together. A box and its lid sit side by side, with the lid upside down, and reach the plate as two objects. `GeneratorMaker` saves the model into the capture's next iteration as `vN/<name>.stl`, beside `generator.json` (the generator run, forge `spec/generator-run.schema.json`: the generator, its values and the outputs, so it can be made again). Older projects may hold a `<name>.part.json` there, which the app no longer reads. The project is saved, Create starts a fresh capture, and the model opens on the plate.
- **Save for Later** (a text button under Make It) keeps a capture with no model.

## Saving (D-12)
Save for Later (the typing page's, or Scan's top-row Save on the camera page) makes a **new project** in the Library's save location (*On My iPhone › Thingforge* unless the person chose another folder, [files-and-ar.md](../app/files-and-ar.md#where-projects-are-the-librarys-folders-d-12-rev-6)), named from the description:
```
<description's first words>/
  forge.json                       # name, created, captures
  captures/2026-12-10T1532/        # UTC
    capture.json
    photos/photo-001.heic …
    images/  checkpoint/           # Object Capture, if it ran
```
Files are staged in a temporary folder while capturing and copied in one coordinated write (`ProjectStore.ProjectWriter`), so iCloud sees the project arrive whole. Nothing else in the folder is touched, and nothing leaves the device (D-24).

## Object Capture
Apple's `ObjectCaptureView` does the guidance; Forge adds Continue → Start capture → (pass complete) the review (below), Finish early, and Cancel. Over-capture is on; images and checkpoint go into the capture's folder (Object Capture keeps the LiDAR depth and gravity in each image's metadata, which is where the model's real-world scale comes from). The live camera stops while it runs; until Object Capture's own camera is tracking, the flow says "Starting the camera…" instead of a black view with Continue. Make a model opens only after the walk-around has finished dismissing. Devices without Object Capture take photos by hand with the coverage hints (20 or more, two heights).

## Make a model: scan to printable, no AI
_Built for [forge-ios#40](https://github.com/h3ckman/forge-ios/issues/40), 2026-12-11. Plan: forge `docs/scanning.md` ("The best of both pipeline", steps 1–5)._

**Photos from anywhere:** besides the guided walk-around and the shutter, Scan's *Photos* tool and the Scan card's **Add photos** take images from Photos (`PhotosPicker`, in their own format) or Files. Each is readied as it arrives (`CaptureKit.PhotoPreparation`): HEIC and JPEG within this device's `PhotogrammetrySession.limits.maximumInputImageDimension` keep their bytes under the extension their contents have (the picker's suggested extension can be wrong, and the session reads a folder by extension); anything else (PNG, ProRAW DNG, oversized) is re-encoded as HEIC at that size with its camera metadata. While picked photos arrive the card reads "7 photos · adding 22 more…" and Make a model waits. All of them go into the capture's `photos/`; with a walk-around as well, the capture is *mixed* and both sets are built together (hard links in a temporary input folder, so nothing is copied). The card counts photos against Apple's guidance (20 to 200 close-up photos with about 70 % overlap: 20+ to try, 50+ for a good model, 80+ for detail; `PhotoRecommendation`).

**Coverage, as suggestions:** the review runs a quick `PhotogrammetrySession` poses pass, places each camera, and shows a ring of eight sides named from the first photo (front, front left, left, …) plus the top, each filled by how well it's covered (three photos per 45° side, four from above; `PhotoCoverage`). The thinnest sides become prompts ("Take 3 more from the back"); *Another Pass* returns to the camera with the prompt on the Scan card, counting down as photos come. Photos that didn't match the others are reported. Nothing blocks building.

**The review before building** ([forge-ios#183](https://github.com/h3ckman/forge-ios/issues/183), create-camera plan E7, mockups round 3 Flow 6): every scan stops here before building. `ScanReview` decides what it says. `ScanReviewLayout` puts the stage on top with the checklist in a card under it; on a wide window or a phone on its side, the checklist is a column on the right.
- **After a walk-around pass**, inside the walk-around while Object Capture's session is still open. The stage is `ObjectCapturePointCloudView` with the shots' places; it turns with a drag. Object Capture doesn't say how many points it has, so the caption reads "Drag to turn · N photos".
  - **Make a Model** finishes and builds straight away.
  - **Scan the Bottom** starts a pass with the object turned over (`beginNewScanPassAfterFlip`); once the bottom has been seen, it becomes **Another Pass**.
  - The ring counts passes: one pass sees the eight sides, the top needs a second, higher pass, and the bottom needs a turned-over pass.
  - *Finish early* skips this and opens the review in Make a model without building.
- **After a photo scan**, as Make a model's first screen. The poses pass runs by itself where the device can. The stage shows the cameras where it placed them (`PlacedCamerasView`, seen a little from above, front nearest, drag to turn), with "26 photos, placed where they were taken". **Another Pass** returns to the camera with the thinnest side on the Scan card. When this screen follows a walk-around, it has no second action, since the walk-around's session is gone, and the poses pass on its images fills the ring.
- **On both:**
  - The coverage ring, with thin sides in amber.
  - One headline ("Back is thin") and what to do about it ("Take 3 more from the back. The bottom hasn't been seen.").
  - The LiDAR size, "≈ 160 × 70 × 95 mm · LiDAR ±8 mm", when the capture has a LiDAR reading for each of the overall width, depth and height prompts (newest of each, widest tolerance; E-AR's *Use* adds them).
  - **Add Photos** opens the camera; hold it for Photos or Files.
  - Where the device can't build, the primary action asks the Mac. *Ask my Mac for full detail* and, for photos, *Walk around instead* are in the More menu.
  - Advice (too few photos, the device's photo limit, photos that didn't match) sits under the actions. Nothing blocks building.

**Make a model** opens when an Object Capture walk-around finishes, and from Scan's line over the camera, the Scan card or the typing page's Make It once there's a walk-around or 20 photos.
1. **Build** (`CaptureKit.Reconstruction`): `PhotogrammetrySession` on the device at `.reduced`, the only level the iOS SDK offers, reusing Object Capture's checkpoint; progress with its stage and time left, Stop, and a `BGContinuedProcessingTask` (`SliceActivity(kind: .scan)`, `<bundle id>.scan.*`) so it keeps going in the background. Writes `model.usdz` into the capture folder and records it in `capture.json` (`model`). Where the device can't reconstruct, or for more detail, **Ask my Mac** writes `request.json` ([`spec/reconstruction-request.schema.json`](../../spec/reconstruction-request.schema.json)) for the Mac helper (forge D-19) to build `model_raw.usdz` at `.raw`; the helper isn't built yet.
2. **Read** (`CaptureKit.ScanReading`): geometry through Sampo3D's USD reader (ModelIO underneath) with every node's transform, in the file's own numbers (`ViewportReadOptions.unconverted`), since the recipe's first step converts them; `metersPerUnit` and `upAxis` from the USD stage through iOS 27's USDKit, so units are read, not assumed. Where USDKit isn't there (macOS 26 test hosts) it takes Object Capture's meters, Y up, and the form says so.
3. **Make it printable** (`PrintableScan` in the app, each step Sampo3D's geometry core, `Sampo3DGeometry`):
   - **Units and axes:** ×1000 to mm; Y up becomes Z up with a quarter turn about X that keeps handedness (+Y → +Z, +Z → −Y), so faces stay outward.
   - **Repair** (`repaired`): weld the texture seams (0.001 mm), drop degenerate and repeated faces and any third face on an edge, drop floating specks under 1 % of the largest piece, orient faces consistently and outward, and fill every hole; then the mesh's health says whether it's watertight.
   - **Decimate** (`decimated`) over 200,000 triangles, keeping a watertight surface watertight.
   - **Flat base:** a horizontal cut (`cut(by:)`) at the core's suggested base (`suggestedBase`, the patch of tabletop or ragged rim at a scan's foot), adjustable with a slider against a side view; the cut is capped flat, rings and holes included, and a repair after it closes what the cap couldn't.
   - **Size:** uniform scale so the width, depth or height matches a capture dimension's best reading (D-45 fused dimensions) or a typed value.
4. **Use this model:** writes `vN/<name>.stl` and `vN/<name>.3mf` (millimeters, provenance in its metadata) with Sampo3DFormats' writers, and `vN/<name>.recipe.json`, saves the capture as a new project in one write (D-12), and opens the Workspace with the model on the plate, slicing into `vN/`.

**When it can't build** ([forge-ios#59](https://github.com/h3ckman/forge-ios/issues/59)): `PhotogrammetrySession` fails with its public `RealityFoundation.PhotogrammetrySession.Error` or, during processing, the framework's internal `CoreOC.PhotogrammetrySession.Error`, seen only as a bridged domain and case index. Read from the iOS 27 CoreOC binary, its cases are `reconstructionError`, `snapshotURLError`, `imageURLError`, `initError`, `requestError`, `sampleError`, `processError` (6) and `storageFull`. `ReconstructionFailure` classifies both; Make a model says what happened and what to do in plain words (for error 6 on photos: they couldn't be matched to each other), offers **Walk around instead** (a guided capture built from its images alone) and **Ask my Mac instead**, and logs the raw error and each unusable image's reason (`app.forge.CaptureKit`, *Reconstruction*). Apple's documentation says iOS reconstructs from ordinary photos as well as Object Capture's, so imported photos aren't refused up front; the review says they must all be of one object, taken all round it, and how many this device uses.

**Recorded and replayable:** the recipe ([`spec/mesh-recipe.schema.json`](../../spec/mesh-recipe.schema.json)) lists the source model and every step as data (`convertUnits`, `repair`, `decimate`, `planeCut`, `scale`, `centerOnBed`); Sampo3D's `MeshRecipe.apply` rebuilds the same mesh from the same source read unconverted, deterministically, so the Mac's `.raw` model can go through the same steps. forge D-51's shared shape-operation format (with a mesh-reference leaf) hasn't landed; when it does, `planeCut` and `scale` map onto its cut and scale operations and the recipe becomes a document in it (follow-up on #40).

**Needs a device check:** the walk-around review (the point cloud turning with a drag, Scan the Bottom continuing the session, Make a Model after finishing), Object Capture → reconstruction end to end, building from library photos after #59 (whether error 6 was the photos or their format), the poses pass on imported photos (whether library photos carry gravity, so "above" is right), background continuation, ModelIO's reading of Object Capture's USDZ (units and transforms), the base suggestion and scale on real scans (forge spike S2), and time and memory at `.reduced`.

## Not yet
- AI: building the part from the suggested generator (the generators core, D-61; Make It is being rethought), an AI conversation behind *Answer a few questions*, cloud generation and gap-filling as an opt-in (D-38); plain-language controls such as accuracy ↔ speed.
- The Mac helper itself (D-19), scale transfer (ICP), and `scan` readings taken off the reconstructed model; reopening a saved capture's model to change its cut or size.
- Saving into an existing project (as a new capture there), and restoring an unsaved capture after the app is closed (staging is in the temporary folder).
- Turntable mode, scale-reference detection, snapping measuring points to edges.
- Checks on a real device: LiDAR measuring accuracy, photo orientation in every interface orientation (now from the view rotation angle), the depth overlay (D2, D4, D5 above), Object Capture end to end.
