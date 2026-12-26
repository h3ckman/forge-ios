# Create: parts to fit, copies of objects, and generators

**Status:** Current · **Updated:** 2026-12-25 · [h3ckman/forge-ios#473](https://github.com/h3ckman/forge-ios/issues/473), [h3ckman/forge-ios#415](https://github.com/h3ckman/forge-ios/issues/415), [h3ckman/forge-ios#428](https://github.com/h3ckman/forge-ios/issues/428)

Create makes a part to fit, or a copy of an object's shape. A part can start from a generator's settings, words, a few numbers, photos, a LiDAR measurement, an Object Capture walk-around, or AI's suggestions, in any combination, and every size shows where its number came from. Nothing in Create needs a printer, a projects folder or the camera (forge D-36), and nothing leaves the device unless the person picks a cloud AI (D-24).

How each screen is built, with its kit pieces, Apple's examples and its states: [`ui/screens.md`](../ui/screens.md#create-phase-2-c1), *Create* and *The camera and scan*. This page says what Create does and how its data works. Shared plan in forge: `docs/decisions/D-45-create-camera-first-fused-capture.md`, `docs/scanning.md`, `docs/design-pipeline.md`, `docs/plans/generators.md`; the overhaul's Create plan: forge [`docs/plans/done/ui-overhaul/05-create.md`](https://github.com/h3ckman/forge/blob/main/docs/plans/done/ui-overhaul/05-create.md). The camera's own plan: [`plans/create-camera.md`](../plans/create-camera.md).

## The Create home
Create's tab opens on a page of four parts (`App/Sources/Create/Home`):
- **The camera card**, "Measure or Scan with the Camera": *Measure a Part* opens the camera on Part, *Scan an Object* on Scan. The camera is a full-screen cover that zooms out of the button.
- **Generators**, "Parts made from a few settings": a shelf of tiles.
  - **Describe It** (AI) opens a sheet: a field ("What do you need?") with starter chips, the AI level, and which model answers. Its Make It puts the words in the draft, opens the typing page and runs *Suggest Values* there. With AI off the tile is dimmed and says "Turn on AI in Settings › AI".
  - **Make a Part** opens the typing page.
  - Then each of Sampo3D's generators: Name Keychain, Name Plate, Spacer, Round Holder, Box with Lid, Block and Basic Shape (*Generators* below).
- **Start From:** *New Plate* (an empty plate) and *Import a Model* (an empty plate that opens Files for an STL, 3MF or OBJ). Both have *Test Cube* in their context menus.
- **Continue**, only when there's something: the draft in progress ("3 sizes", "2 photos"), then up to three plates in progress, each with Discard. *See All* lists every plate in progress ("Plates in Progress"). A plate in progress is one saved when its plate was closed (Save Plate); the code calls it a kept plate (`KeptPlates`). On iPad the sidebar's Create › Plates opens the same list.

One draft (`CreateFlow`, holding a `CaptureSession`) is shared by the typing page, the camera and Describe It, so moving between them keeps everything. The home's Measure a Part, Scan an Object, Describe It and Make a Part go on with it too, unless it was [continued from Library](#continuing-a-saved-draft) and has nothing unsaved: then a new draft starts. Settings › Create › *Open Create on the Camera* (off by default) opens the camera when Create first shows in a launch. Shortcuts' *Open the Camera*, the Action button and `forge://create/camera` open it too.

## Two goals, Part · Scan (D-45)
| Goal | Ends in | Inputs, all optional | On the camera |
|---|---|---|---|
| **Part** (the default) | a part made to fit: one of Make a Part's shapes, at the sizes given | the description, LiDAR measurements, typed sizes, photos, AI | *Import* · *Measure* · shutter (a **+** while measuring) · *Enter a Size* · *Guide Me* |
| **Scan** | a copy of the shape: a mesh, repaired, sized | photos taken or imported, the Object Capture walk-around, one measurement for size | *Import* · *Measure* · shutter · *Photos* (held: From Photos, From Files) · *Walk Around* |

`capture.json` records the goal (`goal`; schema [`spec/capture.schema.json`](../../spec/capture.schema.json)). Captures from before the two goals carry a `mode`, which `CaptureGoal(legacyMode:)` in `ProjectFormat` reads as a goal; they're written back with `goal`. *Import* opens Files for a model on a new plate; held, it offers *Import a Model*, *New Plate* and *Test Cube*.

**AI, per capture:** one level, *Off · Help · Lead*, for the whole capture (Help unless the person picks another), capped by the **tier**: no AI → Off; an on-device model → up to Help; Claude with the person's key → Lead. Steps above the tier show disabled with what they need. The tier comes from Settings › AI (`AIServices.tier`, [`ai.md`](ai.md)). The level is set in Describe It's sheet, beside *Suggest Values* on the typing page, and in the camera's More menu. AI shows where it acts: the *Suggest Values* button and the AI mark on values, never a chip over the camera.

**AI is always labeled:** a reading AI produced or changed carries `ai: true` in `capture.json` and an **AI** mark beside its source badge ("6.0 mm, AI-inferred, Apple on device"). AI-touched readings rank below anything measured by the person or a sensor. The capture also records its goal and AI level.

## The typing page
A grouped form at a readable width (`App/Sources/Create/Typing`), titled "New Part" or the description's first words, with *Camera* and ＋ (*New Plate*, *Import a Model*, *Test Cube*) in the bar:
- **The description**, with starter chips while it's empty and "Measure it with the camera" under it.
- **Make It As:** Make a Part's four shapes, Spacer, Round Holder, Box with Lid and Block, then the other generators, which open their editor. The description's words pick a shape until the person picks one (`PartShape.matching`: "spacer", "washer", "box", "holder"…).
- **Dimensions That Matter:** the shape's own sizes (a spacer's outside diameter, hole diameter and height; a box's inside width, depth and height), each typed in place in the person's length unit, with its source badge under its name. A typed number becomes the person's own reading, which outranks every other source; leaving a field unchanged adds nothing. A number still in its field when the draft is saved or made, when *Build Model* opens or when the page is left counts, with no *Done* needed. The camera's *Use* (width, depth, height) stands in for any of them, less the walls where the shape needs an inside size.
- **Suggest Values** (with the AI mark) shows when AI is on and ready; the values it brings land in their rows marked AI-inferred with the model's name, each with *Keep* and *Clear* until decided ([`ai.md`](ai.md#in-create)).
- **Photos** taken so far.
- At the bottom, **Make It** (filled, full width), a line saying what it still needs when the part can't be made yet ("Add the hole diameter to make the spacer."), and **Save Draft**. Neither goes ahead while photos are still arriving; an alert says so. While one runs, nothing on the page can be changed.

## The camera
A full-screen cover, always dark, whatever the system appearance; the tab bar and the print bar hide under it (`App/Sources/Create/Camera`).
- **At the top:** the X, badges (LiDAR or Camera; Macro; Warm Phone or Low Battery), *Full Screen*, *Make It* once the part is ready (otherwise *Save Draft*), and a More menu with *Details* (the panel), *Guide Me* ("A few questions") and AI's level. While measuring: *Undo* and *Done*.
- **One hint at a time** under the top row: what to do while measuring, else the most important of more light, move closer or back, hold steady, more sides. The LiDAR distance shows only inside a hint about distance ("Move closer · 62 cm").
- **Over the tray:** in Scan, the lens picker and a line counting photos ("23 photos · enough to try") with *Build Model* once there's enough; while measuring, the last reading; then the describe field, a real text field (a tap types in place; the sizes that matter show as chips above it while typing).
- **The tray:** the shutter with two tools each side, per goal (the table above).
- **The bottom row:** the last photo (opens the panel at the photos), *Part · Scan* (swiping across the camera also switches), and *Type*, which goes to the typing page keeping everything.
- **Full screen** hides everything but the camera and the shutter; the small button, or a tap on the camera, brings it back.
- **The panel** (*Details*), titled with the description or "New Part": the description with starters, the goal's section (*Guide Me* for Part; the Scan tips and *Add Photos* for Scan), Dimensions with their badges and *Enter a Size*, Photos, and AI. An inspector column on wide windows, a sheet on narrow ones.
- **Without a camera** (the Simulator, no camera access): describing, typing sizes and importing still work (D-36); *Camera access is off* links to Settings.

The camera runs only while the cover shows. It asks for access first, so the permission alert comes over a finished page, and builds the preview only once access is granted ([#230](https://github.com/h3ckman/forge-ios/issues/230)).

## Generators
A generator makes a part from a few settings, with no drawing. The generators are Sampo3D's (`Sampo3DGeometry`, forge D-61): Spacer, Round Holder, Box with Lid, Block, Basic Shape, Name Keychain and Name Plate. Each comes with a manifest (a JSON Schema of its settings) that the app reads.
- **The editor** opens as a full-screen cover from a shelf tile or Make It As, with the generator's name, an X and *Make*. Its form is built from the manifest alone: one section per group, numbers in the person's length unit, choices, fonts, switches; advanced groups fold under More.
- **The size** of what the values make shows first ("82 × 24 × 3.6 mm"), rebuilt a moment after each change.
- **Findings:** the core checks the values and its findings show under the setting they name, in plain words from `GeneratorFindingMessage`. Errors in red stop *Make*; warnings, such as thin strokes or a part bigger than the bed, don't.
- **Make** saves a new project in Library with `v1/<name>.stl` and the run beside it (`generator.json`, forge `spec/generator-run.schema.json`: the generator, its values and the outputs, so it can be made again), named from the manifest ("Mia Keychain"), and opens it on a new plate, one plate object per part. The draft in Create is left as it was.
- **Generators people or AI write** (SCAD scripts with a manifest), and sharing them, are content under Apple's guideline 1.2, not new app features: the rules and what each asks of us are in [`../store/plug-ins-and-generated-content.md`](../store/plug-ins-and-generated-content.md).

## Camera engines and recorded frames
_Built for [forge-ios#148](https://github.com/h3ckman/forge-ios/issues/148) (E0 of [`plans/create-camera.md`](../plans/create-camera.md)), 2026-12-12._

`LiveCamera` is a front over one `CameraEngine` at a time, picked by the **goal and the device** (`CameraEngineKind.for(goal:hardware:)`):

| Goal | With LiDAR | Without LiDAR |
|---|---|---|
| `part` (the default, today's behavior) | `ARCamera` (ARKit, backend `.lidar`) | `PhotoCamera` (AVFoundation, `.camera`) |
| `scan` | `PhotoCamera` | `PhotoCamera` |
| `walkAround` | Object Capture: the live camera stops while the walk-around flow runs it | `PhotoCamera` (photos by hand) |

`LiveCamera(goal:)` or `setGoal(_:)` chooses; a switch stops the running engine and waits until it lets go of the camera before the next starts (starts, stops and switches run one after another), and coverage and the photo count carry over. The preview swaps its view with the engine. `currentEngine` gives the engine itself for what only it does (ARKit's frames); `photoControls` the lens choice (Scan's photo mode, below). The API the Create screen uses is unchanged.

**Without a camera:** `FakeCameraEngine` plays `CameraFrame`s (image, depth with confidence, intrinsics, pose, time) and measures with the same unprojection as ARKit (`Measuring.unproject`). `SyntheticFrames.orbit()` makes them in code: an 84 × 78 × 45 mm box on a checked table, the camera circling it. Tests and previews use `LiveCamera(engine: FakeCameraEngine())`; the Simulator has no camera.

**Recorded frames** (format [`spec/camera-frames.schema.json`](../../spec/camera-frames.schema.json)): a folder with `recording.json` (per frame: time, image size, intrinsics, pose, file names) and `frames/`: the image as HEIC (sensor orientation, no metadata), depth as a 16-bit PNG in tenths of a millimeter, confidence as an 8-bit PNG. `FrameRecording(contentsOf:)` reads one for the fake engine; `FrameRecordingWriter` writes one.

**Recording your own parts (debug builds, a LiDAR iPhone or iPad):**
1. Build and run the Debug configuration from Xcode on the device.
2. Settings (the gear) › Developer › **Record Camera Frames**. Allow the camera.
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

- **The mesh** (E1): ARKit's scene reconstruction (`sceneReconstruction = .mesh`) drawn in the `ARView` as a light white wireframe: what's been seen gets lines, the object in focus gets dots only (so its outline and box read first), and nothing shows where nothing's been seen. Lines fade in three distance bands (to 0.6 m, 1.2 m, 2.5 m; nothing beyond), and only faces turned towards the camera draw, so the far side of things doesn't show through. `DepthOverlayLines` decides the lines and dots (portable, tested); `DepthOverlayRenderer` (in CaptureKit, the only place RealityKit is used besides Object Capture; the plate and View in 3D draw with Sampo3D) builds one RealityKit `LowLevelMesh` per anchor and band off the main actor, when ARKit updates the anchor, the camera has moved 15 cm or the object in focus has changed. In full screen the mesh goes if the frame rate stays under 30 fps for a second (`FrameRateGate`), and comes back above 40. It also goes whenever the phone is warm (`CameraPressure.isElevated`, *serious* and up), the first work shed so tracking and depth keep what they can.
- **The object in focus** (E2): about five times a second, Vision's subject mask (`VNGenerateForegroundInstanceMaskRequest`) on the frame's camera image finds the objects; the one under the last focus (else the middle of the view, else the biggest) is in focus. Its LiDAR depth inside the mask, unprojected as `Measuring.unproject` does, gives its points; the depth just around its footprint gives the surface it stands on. `ObjectBox.fit` puts an upright box round the points (the turn with the smallest footprint, strays more than 2 cm apart dropped, width the longer side). Points from the last eight frames of the same object are pooled, so moving round it fills in sides one view can't see; sizes are smoothed. `ObjectInFocusTracker` holds the result; the camera draws the outline, the box with corner dots and hidden edges dashed, and under it the size line, "≈ 84 × 45 × 78 mm · LiDAR ±9" (width × depth × height), with the measuring tolerance rule. A tap on another object moves the focus to it.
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
Like Apple's Measure: *Measure* in the camera's tray shows a reticle in the middle and the shutter turns into **+**; tapping the view also places a point. Two points make a length. Each point is the LiDAR depth under it unprojected with the camera's intrinsics (`Measuring.unproject`), so the number comes from depth, not from plane estimates. Without LiDAR, Measure opens *Enter a Size* and says why: Thingforge doesn't offer a number it can't stand behind.

**Tolerance:** ±(5 mm + 1 % of the distance from the camera), doubled when either point's depth confidence isn't high, rounded up to whole millimeters. Deliberately wide (published tests of phone LiDAR find about a centimeter of error at arm's length); forge spike S2 replaces it with measured figures.

**Too uncertain to use:** a sensor reading whose tolerance is more than a fifth of its value (`Measuring.maximumRelativeTolerance`) can't tell a fit from a miss: 23.7 mm ±10 mm (the first device test) says little more than "two or three centimeters". With a 5 mm floor, LiDAR can't measure anything under about 25 mm usefully at any distance. Naming such a measurement says so in plain words and offers a field for the calipers' value; the reading is kept but marked orange with "Too uncertain to use", and its dimension stays under *Still wanted*.

## Fused dimensions (the data model)
`ProjectFormat` (portable, MPL-2.0): a `CaptureRecord` holds the description, photos, the Object Capture images folder, and `PartDimension`s. Each dimension keeps every `DimensionReading` (value in mm, `source`: typed, LiDAR, scan or AI-inferred, ± tolerance, time, and an `ai` flag). The one used (`best`):
1. the person's own measurement, their latest if there are several (a second value is a correction);
2. otherwise the sensor reading with the smallest tolerance;
3. otherwise an inferred or AI-touched value.

Shown as the value plus a badge: "measured" (green), "LiDAR ±8 mm" (blue), "AI-inferred" (purple, once AI exists); weaker readings stay listed underneath ("Also 27.0 mm, LiDAR ±9 mm"). Schema and example: [`spec/capture.schema.json`](../../spec/capture.schema.json).

## Making a part
Built on Sampo3D's geometry core in [forge-ios#404](https://github.com/h3ckman/forge-ios/pull/404). **Make It** is the way forward for both goals: on the typing page and at the top of the camera. For Scan it opens Build Model (below). For Part:
- **What's missing:** when the part can't be made yet, the line under Make It says why; on the camera, Make It opens the typing page, which says the same.
- **Building it:** each of Make a Part's shapes is a generator in Sampo3D's geometry core. `PartPlan` turns the sizes into the generator's values and asks the core's `Generators.check` whether they make a part; its errors say what to change in the person's units ("Make it at least 3 mm tall, so there's room inside above its floor."). `Generators.build` makes it, with the generators' own 2 mm walls and floors and 0.3 mm clearance where parts fit together. A box and its lid sit side by side, the lid upside down, and reach the plate as two objects.
- **Saving it:** `GeneratorMaker` saves the model into the capture's next iteration as `vN/<name>.stl`, beside `generator.json`. The project is saved, Create starts a fresh draft, and the model opens on a new plate, which slices into the project. Older projects may hold a `<name>.part.json` there, which the app no longer reads.

## Saving a draft (D-12)
**Save Draft** (on the typing page, or at the top of the camera) makes a **new project** in Library's save location (*On My iPhone › Thingforge* unless the person chose another folder, [files-and-ar.md](../app/files-and-ar.md#where-projects-are-the-librarys-folders-d-12-rev-6)), named from the description, and a fresh draft starts ("Saved to Library"):
```
<description's first words>/
  forge.json                       # name, created, captures
  captures/2026-12-10T1532/        # UTC
    capture.json
    photos/photo-001.heic …
    images/  checkpoint/           # Object Capture, if it ran
```
Files are staged in a temporary folder while capturing and copied in one coordinated write (`ProjectStore.ProjectWriter`), so iCloud sees the project arrive whole. Nothing else in the folder is touched, and nothing leaves the device (D-24).

### Continuing a saved draft
The page of a project that holds a capture and no model has **Continue** ([h3ckman/forge-ios#473](https://github.com/h3ckman/forge-ios/issues/473)). It opens the newest capture on Create's typing page with everything it was saved with: the description, goal, shape (`partShape` in `capture.json`), sizes with all their readings and AI marks, photos with their depth files, and walk-around images. A project with a model, a scan's own `model.usdz` included, has no Continue. The project's page reads its captures afresh each time it opens or is pulled down, since iCloud can bring one after Library listed the project.
- **Opening only reads.** `SavedCapture` (ProjectStore) copies the draft's files into a new staging folder; the project changes only on a save.
- **When Create holds a draft that isn't saved,** a dialog asks first: *Discard Draft*, *Save Draft*, or cancel. Continue on the draft that's already open goes back to it as it is. A draft that's still being saved can't be discarded.
- **What it won't open,** each with its own message: a `capture.json` that can't be read; one that holds anything this version would lose by saving it (a newer Thingforge's); files that are still only in iCloud, or missing.
- **Whose draft is open:** the typing page says *From Library* under its title. Create's home starts a new draft in place of a continued one with nothing unsaved, which stays in Library as it is; the typing page's Camera and the Action button's always go on with the open draft (`CreateFlow.startWithCamera`, `openCamera`).
- **Saving goes back into the same project,** from *Save Draft*, *Make It* and a scan's *Build Model* alike, wherever new projects save; the project keeps its name. `ProjectWriter.updateProject` adds the new files first, each under a name that isn't taken, and replaces `capture.json` last, in one coordinated write that holds the project's folder and `capture.json` itself, so another app's or iCloud's coordinated change waits. `capture.json` is compared with what was read at the start and again right before it's replaced. Nothing else there is changed or deleted, `forge.json` included. A model goes into the project's next free `vN/`; a second walk-around gets `images-2/` and `checkpoint-2/`.
- **When a save fails,** the files it had added are taken out again one by one, with the folders it made that hold nothing else; the draft stays in Create, and an alert says why. If `capture.json` changed since the draft was opened (another device, through iCloud), nothing is saved over it.
- **Save as New Project:** when the draft in Library changed, or its project is gone, that alert offers it beside Cancel, after *Save Draft*, *Make It* and *Use This Model*. It saves everything the draft has as a new project in the save location, its capture's folder under the same name, and goes on as the button does; the project it came from isn't touched (`CaptureSession.startNewProject`). Other failures, such as a full disk, and Library's dialog only say why.

## Object Capture
*Walk Around* in Scan starts it. Apple's `ObjectCaptureView` does the guidance; Thingforge adds Continue → Start capture → (pass complete) the review (below), *Finish early*, and the X. Over-capture is on; images and checkpoint go into the capture's folder (Object Capture keeps the LiDAR depth and gravity in each image's metadata, which is where the model's real-world scale comes from). The live camera stops while it runs; until Object Capture's own camera is tracking, the flow says "Starting the camera…" instead of a black view with Continue. Build Model opens only after the walk-around has finished dismissing. Devices without Object Capture take photos by hand with the coverage hints (20 or more, two heights).

## Build Model: scan to printable, no AI
_Built for [forge-ios#40](https://github.com/h3ckman/forge-ios/issues/40), 2026-12-11. Plan: forge `docs/scanning.md` ("The best of both pipeline", steps 1–5)._

**Photos from anywhere:** besides the guided walk-around and the shutter, Scan's *Photos* tool and the panel's **Add Photos** take images from Photos (`PhotosPicker`, in their own format) or Files. Each is readied as it arrives (`CaptureKit.PhotoPreparation`): HEIC and JPEG within this device's `PhotogrammetrySession.limits.maximumInputImageDimension` keep their bytes under the extension their contents have (the picker's suggested extension can be wrong, and the session reads a folder by extension); anything else (PNG, ProRAW DNG, oversized) is re-encoded as HEIC at that size with its camera metadata. While picked photos arrive the photo line reads "7 photos · adding 22 more…" and Build Model waits. All of them go into the capture's `photos/`; with a walk-around as well, the capture is *mixed* and both sets are built together (hard links in a temporary input folder, so nothing is copied). The photo line counts photos against Apple's guidance (20 to 200 close-up photos with about 70 % overlap: 20+ to try, 50+ for a good model, 80+ for detail; `PhotoRecommendation`).

**Coverage, as suggestions:** the review runs a quick `PhotogrammetrySession` poses pass, places each camera, and shows a ring of eight sides named from the first photo (front, front left, left, …) plus the top, each filled by how well it's covered (three photos per 45° side, four from above; `PhotoCoverage`). The thinnest sides become prompts ("Take 3 more from the back"); *Another Pass* returns to the camera on Scan with the prompt in its photo line, counting down as photos come. Photos that didn't match the others are reported. Nothing blocks building.

**The review before building** ([forge-ios#183](https://github.com/h3ckman/forge-ios/issues/183), create-camera plan E7, mockups round 3 Flow 6): every scan stops here before building. `ScanReview` decides what it says. `ScanReviewLayout` puts the stage on top with the checklist in a card under it; on a wide window or a phone on its side, the checklist is a column on the right.
- **After a walk-around pass**, inside the walk-around while Object Capture's session is still open. The stage is `ObjectCapturePointCloudView` with the shots' places; it turns with a drag. Object Capture doesn't say how many points it has, so the caption reads "Drag to turn · N photos".
  - **Make a Model** finishes and builds straight away.
  - **Scan the Bottom** starts a pass with the object turned over (`beginNewScanPassAfterFlip`); once the bottom has been seen, it becomes **Another Pass**.
  - The ring counts passes: one pass sees the eight sides, the top needs a second, higher pass, and the bottom needs a turned-over pass.
  - *Finish early* skips this and opens Build Model's review without building.
- **After a photo scan**, as Build Model's first screen. The poses pass runs by itself where the device can. The stage shows the cameras where it placed them (`PlacedCamerasView`, seen a little from above, front nearest, drag to turn), with "26 photos, placed where they were taken". **Another Pass** returns to the camera with the thinnest side in Scan's photo line. When this screen follows a walk-around, it has no second action, since the walk-around's session is gone, and the poses pass on its images fills the ring.
- **On both:**
  - The coverage ring, with thin sides in amber.
  - One headline ("Back is thin") and what to do about it ("Take 3 more from the back. The bottom hasn't been seen.").
  - The LiDAR size, "≈ 160 × 70 × 95 mm · LiDAR ±8 mm", when the capture has a LiDAR reading for each of the overall width, depth and height prompts (newest of each, widest tolerance; E-AR's *Use* adds them).
  - **Add Photos** opens the camera; hold it for Photos or Files.
  - Where the device can't build, the primary action asks the Mac. *Ask My Mac for Full Detail* and, for photos, *Walk Around Instead* are in the More menu.
  - Advice (too few photos, the device's photo limit, photos that didn't match) sits under the actions. Nothing blocks building.

**Build Model** is a dark full-screen cover. It opens when an Object Capture walk-around finishes, and from *Build Model* in Scan's photo line or the panel, or Make It on a scan draft, once there's a walk-around or 20 photos.
1. **Build** (`CaptureKit.Reconstruction`): `PhotogrammetrySession` on the device at `.reduced`, the only level the iOS SDK offers, reusing Object Capture's checkpoint; progress with its stage and time left, Stop, and a `BGContinuedProcessingTask` (`SliceActivity(kind: .scan)`, `<bundle id>.scan.*`) so it keeps going in the background. Writes `model.usdz` into the capture folder and records it in `capture.json` (`model`). Where the device can't reconstruct, or for more detail, **Ask My Mac** writes `request.json` ([`spec/reconstruction-request.schema.json`](../../spec/reconstruction-request.schema.json)) for the Mac helper (forge D-19) to build `model_raw.usdz` at `.raw`; the helper isn't built yet.
2. **Read** (`CaptureKit.ScanReading`): geometry through Sampo3D's USD reader (ModelIO underneath) with every node's transform, in the file's own numbers (`ViewportReadOptions.unconverted`), since the recipe's first step converts them; `metersPerUnit` and `upAxis` from the USD stage through iOS 27's USDKit, so units are read, not assumed. Where USDKit isn't there (macOS 26 test hosts) it takes Object Capture's meters, Y up, and the form says so.
3. **Make it printable** (`PrintableScan` in the app, each step Sampo3D's geometry core, `Sampo3DGeometry`):
   - **Units and axes:** ×1000 to mm; Y up becomes Z up with a quarter turn about X that keeps handedness (+Y → +Z, +Z → −Y), so faces stay outward.
   - **Repair** (`repaired`): weld the texture seams (0.001 mm), drop degenerate and repeated faces and any third face on an edge, drop floating specks under 1 % of the largest piece, orient faces consistently and outward, and fill every hole; then the mesh's health says whether it's watertight.
   - **Decimate** (`decimated`) over 200,000 triangles, keeping a watertight surface watertight.
   - **Flat base:** a horizontal cut (`cut(by:)`) at the core's suggested base (`suggestedBase`, the patch of tabletop or ragged rim at a scan's foot), adjustable with a slider against a side view; the cut is capped flat, rings and holes included, and a repair after it closes what the cap couldn't.
   - **Size:** uniform scale so the width, depth or height matches a capture dimension's best reading (D-45 fused dimensions) or a typed value.
4. **Use This Model:** writes `vN/<name>.stl` and `vN/<name>.3mf` (millimeters, provenance in its metadata) with Sampo3DFormats' writers, and `vN/<name>.recipe.json`, saves the capture in one write (D-12), as a new project or [back into the one it was continued from](#continuing-a-saved-draft), and opens the model on a new plate once the covers have closed, slicing into `vN/`.

**When it can't build** ([forge-ios#59](https://github.com/h3ckman/forge-ios/issues/59)): `PhotogrammetrySession` fails with its public `RealityFoundation.PhotogrammetrySession.Error` or, during processing, the framework's internal `CoreOC.PhotogrammetrySession.Error`, seen only as a bridged domain and case index. Read from the iOS 27 CoreOC binary, its cases are `reconstructionError`, `snapshotURLError`, `imageURLError`, `initError`, `requestError`, `sampleError`, `processError` (6) and `storageFull`. `ReconstructionFailure` classifies both; Build Model says what happened and what to do in plain words (for error 6 on photos: they couldn't be matched to each other), offers **Walk Around Instead** (a guided capture built from its images alone) or **Try Again**, and **Ask My Mac Instead**, and logs the raw error and each unusable image's reason (`app.forge.CaptureKit`, *Reconstruction*). Apple's documentation says iOS reconstructs from ordinary photos as well as Object Capture's, so imported photos aren't refused up front; the review says they must all be of one object, taken all round it, and how many this device uses.

**Recorded and replayable:** the recipe ([`spec/mesh-recipe.schema.json`](../../spec/mesh-recipe.schema.json)) lists the source model and every step as data (`convertUnits`, `repair`, `decimate`, `planeCut`, `scale`, `centerOnBed`); Sampo3D's `MeshRecipe.apply` rebuilds the same mesh from the same source read unconverted, deterministically, so the Mac's `.raw` model can go through the same steps. forge D-51's shared shape-operation format (with a mesh-reference leaf) hasn't landed; when it does, `planeCut` and `scale` map onto its cut and scale operations and the recipe becomes a document in it (follow-up on #40).

**Needs a device check:** the walk-around review (the point cloud turning with a drag, Scan the Bottom continuing the session, Make a Model after finishing), Object Capture → reconstruction end to end, building from library photos after #59 (whether error 6 was the photos or their format), the poses pass on imported photos (whether library photos carry gravity, so "above" is right), background continuation, ModelIO's reading of Object Capture's USDZ (units and transforms), the base suggestion and scale on real scans (forge spike S2), and time and memory at `.reduced`.

## Not built yet
- A Notes field on a capture, reading a caliper's display, a credit card as a size reference, and Check Fit in AR.
- A generator's fit or notes beyond the Clearance its manifest offers; reopening a saved generator run to change it; presets in the app; Customize from Discover.
- Hooks, brackets, cable clips and knobs: AI's templates name them ([`ai.md`](ai.md)), but no generator builds them yet.
- AI picking and filling a generator from Describe It (today it fills Make a Part's sizes), an AI conversation behind *Guide Me*, and AI corrections of LiDAR readings.
- The Mac helper itself (D-19), scale transfer (ICP), and `scan` readings taken off the reconstructed model; reopening a saved scan's model to change its cut or size.
- Adding a new capture to an existing project, continuing a draft whose project already has a model, and restoring an unsaved draft after the app is closed (staging is in the temporary folder).
- Turntable mode, scale-reference detection, snapping measuring points to edges, and opening Create from Camera Control or the Lock Screen.
- Checks on a real device: LiDAR measuring accuracy, photo orientation in every interface orientation, the depth overlay (D2, D4, D5 above), Camera Control (D3), Object Capture end to end.
