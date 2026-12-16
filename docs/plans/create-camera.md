# Plan: Create's camera and depth ([h3ckman/forge-ios#142](https://github.com/h3ckman/forge-ios/issues/142))

**Status:** In progress: E0 (the engine split) built ([#148](https://github.com/h3ckman/forge-ios/issues/148)); E-Photo (E3, E4, E8's pressure and low light, the goal switching the engine, Measure in Scan on ARKit) built ([#184](https://github.com/h3ckman/forge-ios/issues/184)); E-AR (E1, E2, E6, E8's rotation) built ([#181](https://github.com/h3ckman/forge-ios/issues/181)); E-Review (E7) built ([#183](https://github.com/h3ckman/forge-ios/issues/183)); E-Control (E5) built ([#182](https://github.com/h3ckman/forge-ios/issues/182), D3 open) · **Updated:** 2026-12-13

**Goal:** Create's camera shows what it sees in depth and uses the iPhone's camera fully. A light mesh over what's been seen, the object in focus outlined with a 3D box and a live size, depth kept with every photo, macro and lens switching for small parts, Camera Control, tap to focus, and a review before building a model. Every number keeps its source and tolerance (D-45's fused dimensions), and nothing leaves the device (D-24).

Decided in the navigation rework: forge D-45's 2026-12-12 update, [`navigation-rework.md`](done/navigation-rework.md) §7 (research, APIs, what each buys), mockups round 3 Flows 5, 6 and 9 ([`mockups/navigation-rework/round-3/`](../mockups/navigation-rework/README.md)). This plan is how it gets built. It follows session C of [`navigation-build.md`](done/navigation-build.md), which leaves the camera page's layout ready (four rows, *PART · SCAN*, full screen) without any of this.

## The constraint that shapes it: three camera engines, one at a time
| Engine | Gives | Doesn't give | Used for |
|---|---|---|---|
| **ARKit** (`ARView`, today's LiDAR path) | scene depth, the scene mesh, world tracking, measuring | macro, a choice of lens, Camera Control's sliders, depth inside photos | goal **Part** on LiDAR devices |
| **AVFoundation** (`AVCaptureSession`, today's non-LiDAR path) | the virtual triple camera with automatic macro, lens choice, focus and exposure points, LiDAR depth inside HEIC photos (`builtInLiDARDepthCamera`), Camera Control's controls | the mesh, world tracking | goal **Scan**'s photos, and every goal on devices without LiDAR |
| **Object Capture** (`ObjectCaptureSession`) | its own guided walk-around, point cloud and coverage | anything of ours while it runs | *Walk around* |

Today `LiveCamera` picks the engine by device: ARKit with LiDAR, AVFoundation otherwise. After this plan, on a LiDAR device **the goal picks it**: Part uses ARKit and Scan uses AVFoundation. Switching goal stops one session and starts the other (about half a second; a short cross-fade hides it). People never choose an engine.

## Pieces
**E0 · Split `LiveCamera` by engine** (first, so the pieces after it don't collide)
- Split `CaptureKit/LiveCamera.swift` (about 400 lines today) into `ARCamera`, `PhotoCamera` and a `LiveCamera` front that picks the engine by goal and device and keeps today's API (`start`, `stop`, `takePhoto`, `depthPoint(at:)`, `conditions`).
- A `CameraEngine` protocol, so tests and previews run on a fake engine fed with recorded frames (depth maps, images, poses) from a device.
- No behaviour change; the existing tests stay green.

**E1 · Depth you can see (ARKit)**
- Turn on scene reconstruction (`sceneReconstruction = .mesh`, where supported). Draw the mesh in the `ARView` as a light wireframe, with three looks:
  - **seen:** the surroundings;
  - **on the object in focus:** dots only, so the outline and box read first (round 3's 5.1);
  - **not seen yet:** nothing.
- It fades with distance.
- Off in full screen if the frame rate drops below 30 fps.
- Budget: under 4 ms a frame on an A17 Pro.

**E2 · The object in focus (ARKit, Vision)**
- About 5 times a second, Vision's subject mask (`VNGenerateForegroundInstanceMaskRequest`) on `ARFrame.capturedImage` finds the prominent object.
- The LiDAR depth inside the mask, unprojected with the camera's intrinsics (as `Measuring.unproject` does), gives its points. An oriented 3D box around them, kept upright on the support plane, gives width, depth and height.
- Draw the outline and the box: corner dots, hidden edges dashed.
- The size line under the box, "≈ 84 × 45 × 78 mm · LiDAR ±8", with tolerance from the existing rule: ±(5 mm + 1 % of distance), doubled at low confidence.
- A tap on another object switches to it.
- *Use* adds three LiDAR readings (Width, Depth, Height) to the capture through `CaptureSession.add`. They rank below anything measured by hand. A reading too uncertain to use is marked as today, under 25 mm and the like.

**E3 · Depth kept with photos**
- **Scan's photos (AVFoundation):** `builtInLiDARDepthCamera` with `isDepthDataDeliveryEnabled`, set before the session runs. The depth map goes inside each HEIC, as Object Capture's images carry it, so `PhotogrammetrySession` gets real scale from hand-taken photos.
- **Part's photos (ARKit):** a still from `captureHighResolutionFrame`, at the format from `recommendedVideoFormatForHighResolutionFrameCapturing`. Its depth map (16-bit PNG) and intrinsics (JSON) are saved under the photo's name in the capture's `depth/`. Built that way, not in `photos/` as first planned, because `PhotogrammetrySession` reads `photos/` whole as images. Whether the high-resolution frame carries depth is a device check (D1); if it doesn't, save the latest regular frame's depth.
- `spec/capture.schema.json`: an optional `depth` per photo (file and intrinsics).
- `ScanReading` can use the depth later; not in this plan.

**E4 · Scan's photo mode on AVFoundation: macro, lenses, focus**
- *As built (#184):* the LiDAR camera can't switch lenses itself, so on LiDAR phones 1× runs `builtInLiDARDepthCamera` (depth in each photo), and Macro, 2× and 5× run the virtual camera. Closer than the wide lens focuses, LiDAR's live depth hands 1× over to the virtual camera for macro, and it comes back when the wide lens is active again (`AutoMacro`). D7 checks it.
- The virtual triple camera (`builtInTripleCamera`, or `builtInDualWideCamera`) with `primaryConstituentDeviceSwitchingBehavior = .auto`, so it moves to the ultra-wide close up, like the Camera app's macro.
- A *Macro* badge while the ultra-wide is the active lens.
- A lens choice, *Macro · 1× · 2× · 5×* (zoom factors per device from `virtualDeviceSwitchOverVideoZoomFactors`).
- **Tap to focus and expose:** `focusPointOfInterest` and `exposurePointOfInterest` with continuous autofocus, a square where tapped. Long-press locks them for a photo series ("AE/AF Lock").
- The coverage ring and photo count stay (`PhotoCoverage`).

**E5 · Camera Control**
- **Click = the shutter**, or *add a point* while measuring: `onCameraCaptureEvent` on the camera page, which also handles the volume buttons. Whether the events arrive while ARKit, not an `AVCaptureSession`, holds the camera is a device check (D3). If they don't, Part's click falls back to the on-screen shutter only.
- **Slide** (AVFoundation only, so Scan's photos): an `AVCaptureIndexPicker` for *Macro · 1× · 2× · 5×* and the system zoom slider, added with `addControl` after setting the controls delegate.
- Launching Create from Camera Control or the Lock Screen needs a `LockedCameraCapture` extension, with no access to the library until unlocked. It's **later**, its own issue.

**E6 · Tap to focus in Part (ARKit)**
- `ARWorldTrackingConfiguration.configurableCaptureDeviceForPrimaryCamera` (iOS 16), with a focus point of interest on a tap, when not measuring. While measuring, a tap places a point, as today.
- Apple warns that big exposure changes hurt tracking: focus only, no exposure lock.
- Device check D4 decides whether it ships.

**E7 · The review before building a model**
- After a walk-around: `ObjectCapturePointCloudView`, drag to turn, with "N points".
- After a photo scan: the cameras placed around the object, from the existing poses pass (`PhotoCoverage`).
- On both:
  - the coverage ring (eight sides plus the top), thin sides in amber with a prompt ("Take 3 more from the back");
  - the LiDAR size from E2, when known;
  - **Make a Model** (primary), **Another Pass** (photos) or **Scan the Bottom** (walk-around), and **Add Photos**.
- Replaces today's jump straight into *Make a model*; `ScanModelView` starts from the review. iPad: the point cloud on the left, the checklist in a column.

**E8 · Small things worth doing with the above**
- `ARSession.viewRotationAngle` and `ARCamera.viewMatrix(viewRotationAngle:)` (iOS 27), so Part's photos come out upright in every orientation (an open device check in `create.md`).
- Thermal and battery: `AVCaptureSystemPressureState` in AVFoundation (iOS 27 adds battery stress), `ProcessInfo.thermalState` under ARKit. Show the hint "Phone is warm: depth may be less accurate", and turn the mesh off first under pressure.
- Low-light noise reduction on the AVFoundation connection (iOS 27, where supported).

**Later, not in this plan:** object tracking with `.referenceobject` to check a printed part's fit against the real one (iOS 27 ARKit); reading a caliper's display with Vision; `SpeechAnalyzer` dictation; the Lock Screen camera (E5).

## Files and parallel sessions
After E0 lands, four sessions can run in parallel, each with its own files:

| Session | Pieces | Owns |
|---|---|---|
| **E0** (first, alone; [#148](https://github.com/h3ckman/forge-ios/issues/148), built) | the split, the fake engine, recorded frames | `Packages/CaptureKit/Sources/CaptureKit/LiveCamera.swift` → `ARCamera.swift`, `PhotoCamera.swift`, `CameraEngine.swift`; also `CameraFrame.swift`, `SyntheticFrames.swift`, `FakeCameraEngine.swift`, `FrameRecording.swift`, `ARFrameRecorder.swift`, `spec/camera-frames.schema.json`, and the app's `System/FrameRecorderView.swift` |
| **E-AR** | E1, E2, E6, E8's rotation | `ARCamera.swift`, new `DepthOverlay*`, `ObjectInFocus*` in CaptureKit; the camera page's overlay layer |
| **E-Photo** | E3, E4, E8's pressure and low light | `PhotoCamera.swift`, `PhotoPreparation.swift`, `spec/capture.schema.json`'s `depth` |
| **E-Control** | E5 | the camera page's capture-event handling, the controls on `PhotoCamera`'s session (coordinate with E-Photo by message) |
| **E-Review** | E7 | `ScanModelView.swift`, `ScanModelSession.swift`, `ObjectCaptureFlow.swift`, new review files |

Shared: the camera page (`CreateView` after session C) gets small hooks from each, the overlay layer, the tap and the capture events. The session that lands second rebases.

## Device checks (Alex runs them on his iPhone, with LiDAR)
Claude never runs anything on Alex's iPhone. Each check is a build with a debug overlay or a log, and a few minutes of Alex's time.

| # | Check | Decides |
|---|---|---|
| D1 | Does `captureHighResolutionFrame` carry `sceneDepth`? | E3's ARKit path |
| D2 | Mesh plus subject mask plus measuring at once: frame rate and heat over 5 minutes | E1/E2's budgets and the order things turn off |
| D3 | Do Camera Control's events arrive while ARKit holds the camera? (steps in `create.md` › *Camera Control*) | E5 in Part: `CameraClick.arKitDelivery` |
| D4 | Tap to focus through ARKit's capture device: does tracking hold? | E6 ships or not |
| D5 | The object box's size against calipers on 5 parts (20–150 mm) | E2's tolerance and when *Use* is offered |
| D6 | Switching goal, ARKit ↔ AVFoundation: time and any flash | the cross-fade |
| D7 | Macro close-ups and `PhotogrammetrySession` with depth-carrying HEICs | E3/E4's value for scans |

Device floor: full features on A17 Pro / M1 and later (D-26). Older LiDAR devices get the box without the mesh if D2 says so. Devices without LiDAR get E4, E5's click and E7, but not E1, E2, E3 or E6.

## Tests
- CaptureKit's geometry is portable and runs on Linux where it can: the box from points, tolerances, the fake engine.
- Swift Testing on recorded frames for the box, the size readings and the depth files.
- Snapshot tests of the overlays on recorded frames at every layout class.
- Previews on recorded frames; the Simulator has no camera.

## Steps, in order
| # | Step | Issue | State |
|---|---|---|---|
| 1 | Session C (Create) lands; E0 runs alongside | see `navigation-build.md` | in progress |
| 2 | E0: the engine split, the fake engine, and a debug recorder Alex runs on his iPhone (built as planned; `docs/features/create.md` › *Camera engines and recorded frames*) | [#148](https://github.com/h3ckman/forge-ios/issues/148) | built, in review |
| 3 | E-AR, E-Photo, E-Control, E-Review in parallel. E-AR built as planned, with points pooled over the last eight frames so the box sees round the object, the mesh off when the phone is warm, and tap to focus behind a developer switch (`docs/features/create.md` › *Depth over the camera*). E-Review: the review, built as planned except that the walk-around's caption counts photos (Object Capture gives no point count) and Scan the Bottom is offered only while the walk-around's session is open (`docs/features/create.md` › *The review before building*) | E-AR [#181](https://github.com/h3ckman/forge-ios/issues/181) (built), E-Photo [#184](https://github.com/h3ckman/forge-ios/issues/184) (built), E-Control [#182](https://github.com/h3ckman/forge-ios/issues/182) (built; D3 open), E-Review [#183](https://github.com/h3ckman/forge-ios/issues/183) (built) | built; device checks next |
| 4 | Device checks D2, D4–D7; tune; update `create.md` and D-45 | to open | after 3 |

## How we'll know it's done
- On a LiDAR iPhone, Part shows the mesh and an outlined object with a live size within D5's measured tolerance, and *Use* adds three readings with their source.
- Scan's photos carry depth, and macro switches on close up.
- Camera Control's click takes the photo, and in Scan its slide picks the lens.
- Every scan stops at the review before building.
- A five-minute session stays above 30 fps without the thermal hint on an A17 Pro.

## Decided (Alex, 2026-12-12)
- **The review and the depth overlay are both wanted, as separate efforts** running in parallel after E0 (E-Review and E-AR in the sessions table).
- **The Lock Screen camera waits:** no issue until the rest has landed.
- **E0 starts now**, alongside the navigation build; the sessions after it start when E0 lands (E-AR, E-Photo and E-Control also need session C's camera page).

- Measure in Scan switches to Part's camera (ARKit) while measuring, then back, with the same fade (decided by the hub overnight, 2026-12-13, for Alex to confirm; other options in the PR).
- **Recording frames: yes.** A debug build records a few minutes of camera frames (images, depth, poses) of Alex's own parts on his iPhone; Alex records them (Claude runs nothing on his iPhone), and they go in the repo like the round-2 photos, metadata stripped. Until they exist, E0's fake engine runs on synthetic frames.

<!-- When it's finished: set **Status:** done (<date>), add the line below, move anything lasting into a decision or a kept-current doc, and move this file to docs/plans/done/ (git mv). Never delete a plan. -->
<!-- **Outcome:** <what landed, what didn't, where it lives now> -->
