# Plan: camera, depth and AR in the Gallery and the kit ([h3ckman/forge-ios#233](https://github.com/h3ckman/forge-ios/issues/233))

**Status:** Draft, for Alex (proposed 2026-12-15) · **Updated:** 2026-12-15 · **Part of:** forge's polish pass: [Phase 0](https://github.com/h3ckman/forge/blob/main/docs/plans/polish/00-phase-0.md) (0b's patterns, overlay study and Capture scene) and [05 Create](https://github.com/h3ckman/forge/blob/main/docs/plans/polish/05-create.md); builds on [`create-camera.md`](create-camera.md) and the [Gallery](../gallery.md)

**Goal:** every piece a camera screen is made of (overlays over the feed, controls over the overlays, the states a camera can be in, and how a theme reaches it) is a kit piece with a Gallery entry. The Gallery shows them over simulated feeds, so they work in the Simulator and in snapshots. A separate internal app, the **Capture lab**, shows the same pieces over the live camera, LiDAR depth and ARKit on a device. Create's camera is then rebuilt from those pieces in its polish wave.

**Why:**
- Alex asked (2026-12-15) about camera-specific components and their combinations and complexions; overlays, control overlays and hidden menus; how an app engages the camera and LiDAR, mesh overlays included; and whether that gets into ARKit.
- Create's camera is the most custom screen we have: it already uses ARKit, AVFoundation, RealityKit, Vision and Object Capture ([`create-camera.md`](create-camera.md), E0–E8), but none of its look lives in the kit. It's `CreateView` plus CaptureKit's renderers (forge's 05 audit).
- The Gallery today has one capture entry, `native.camera-placeholder` (a shutter, a mode strip, a dial and a hint over a dark backdrop). Phase 0 asks for more: the overlay study picks a camera treatment, and scene 8 is Capture. The Gallery's rule is that it depends only on ForgeUI and ForgeTokens, which can't show a live camera.

**The short answer to "does it get into ARKit?":** yes for the app, no for the kit and the Gallery.
- The app already runs ARKit for Part's depth, mesh and measuring, and Object Capture for Scan (D-45).
- The kit stays SwiftUI-only. Anything that lives in the world (the mesh, a 3D box, a pin) reaches the kit as **points already projected onto the screen**, or as a **look** (colors, widths, opacities) that CaptureKit's RealityKit renderer applies. ARKit and RealityKit stay inside CaptureKit and the Capture lab.

## 1. What the platform offers (iOS 27.2 SDK)
Checked against the iOS 27.2 SDK's headers and swiftinterfaces (AVFoundation, ARKit, RealityKit and `_RealityKit_SwiftUI`, VisionKit, `_AVKit_SwiftUI`, LockedCameraCapture). Behavior is from Apple's documentation and WWDC sessions; the device rows marked *check* need a device check.

### AVFoundation: the camera itself
| What | API | Gives us | Needs |
|---|---|---|---|
| The feed | `AVCaptureSession`, `AVCaptureVideoPreviewLayer` (CaptureKit's `CameraPreview` wraps it) | The live image, at the screen's frame rate | Any back camera |
| Lenses and macro | `builtInTripleCamera` / `builtInDualWideCamera` with `primaryConstituentDeviceSwitchingBehavior = .auto`; `virtualDeviceSwitchOverVideoZoomFactors`; iOS 27: `setPrimaryConstituentDeviceSwitchingBehaviorLockedWithDevice` to hold one lens | Automatic macro close up, the 0.5×/1×/2×/5× stops, locking a lens for a series of measurements | Multi-camera iPhones; macro needs an ultra-wide with autofocus (13 Pro and later) |
| Zoom | `videoZoomFactor`, `ramp(toVideoZoomFactor:withRate:)`, `displayVideoZoomFactorMultiplier` | The zoom dial's values and its wheel | Any |
| Focus and exposure | `focusPointOfInterest`, `exposurePointOfInterest`, `setExposureTargetBias`; iOS 27: `isContinuousAutoFocusTrackingEnabled` and `isContinuousAutoFocusTrackingSubjectAcquired`, `enabledExposureSignals` (`.document`, `.subjectMotion`…), lens aperture on devices that have one | Tap to focus, the exposure drag, AE/AF lock, and a "subject held" mark while focus follows the part | Any back camera; aperture *check* on the 2026 Pros |
| Depth in the feed and in photos | `builtInLiDARDepthCamera` (iOS 15.4), `AVCaptureDepthDataOutput`, `AVDepthData`, `isDepthDataDeliveryEnabled` on photos | A per-frame depth map (the heat map) and depth inside each HEIC (Scan's photos, E3) | LiDAR for metric depth; dual-camera phones give rougher disparity depth; TrueDepth only faces the user |
| Camera Control | `AVCaptureSession.supportsControls`, `addControl`, `setControlsDelegate`; `AVCaptureSlider`, `AVCaptureIndexPicker`, `AVCaptureSystemZoomSlider`, `AVCaptureSystemExposureBiasSlider` | The press-and-slide menus on the side button. **The system draws them** over our view; we choose which controls and mirror their values | iPhone 16 and 17 families, except the "e" models (*check* the 2026 lineup); only while an `AVCaptureSession` runs (D3: ARKit open) |
| Hardware shutter | SwiftUI `onCameraCaptureEvent(isEnabled:defaultSoundDisabled:primaryAction:secondaryAction:)` (AVKit, iOS 18, sound option iOS 26) | Camera Control's click and the volume buttons as the shutter | Any iPhone; nothing in the Simulator |
| Health of the session | `AVCaptureSystemPressureState` (iOS 27 adds `.batteryStress`), `interruptionReason`, iOS 27 `isLowLightVideoNoiseReductionEnabled`, `videoRotationAngleRelativeToDeviceOrientation`, `AVCaptureDevice.RotationCoordinator` | The "phone is warm" and "camera in use" states, low light, an upright preview | Any |
| New hardware | iOS 27.1: `builtInOuterUltraWideCamera`, `builtInInnerUltraWideCamera` | A camera per screen on a folding iPhone, so a capture screen must work at both sizes | The foldable |
| Lock Screen launch | `LockedCameraCapture` (an extension) | Opening our camera from Camera Control or the Lock Screen | Later (E5) |

### ARKit: tracking the world
| What | API | Gives us | Needs |
|---|---|---|---|
| World tracking | `ARWorldTrackingConfiguration`, `ARCamera.trackingState` and its reasons | Where the phone is; "tracking limited: move slower" | A12 and later |
| Scene depth | `frameSemantics` `.sceneDepth`, `.smoothedSceneDepth` (with confidence) | Live metric depth per frame | LiDAR |
| The mesh | `sceneReconstruction = .mesh` / `.meshWithClassification`, `ARMeshAnchor` | The light wireframe over what's been seen (E1, CaptureKit's `DepthOverlayRenderer`) | LiDAR |
| Planes | `planeDetection`, `ARPlaneAnchor` | The table under the part, the base cut, placing things | A12 and later; faster and better with LiDAR |
| Raycasting | `raycastQuery(from:allowing:alignment:)`, `ARTrackedRaycast` | Tap-to-measure end points, placing a pin | A12 and later; exact against LiDAR depth |
| World to screen | `ARCamera.projectPoint(_:orientation:viewportSize:)`; iOS 27: `projectPoint(_:viewRotationAngle:viewportSize:)`, `ARSession.viewRotationAngle`, `viewLayer` | **The seam between ARKit and the kit:** 3D points become screen points, which SwiftUI overlays draw | Any ARKit device |
| People occlusion | `.personSegmentationWithDepth` | Hands in front of virtual content | A12 and later |
| Coaching | `ARCoachingOverlayView` | Apple's own "move the phone" animation | Any ARKit device; it's Apple's view, used as is or not at all |
| Object tracking | iOS 27: `trackingObjects` with `.referenceobject` files, `ARObjectAnchor.isTracked` | Following a printed part to check its fit against the real one | Later |
| Camera control under ARKit | `configurableCaptureDeviceForPrimaryCamera`, `captureHighResolutionFrame` | Tap to focus (E6) and full-resolution stills with depth (E3, D1) | Device checks D1, D4 |

### RealityKit: drawing in the world
- **`ARView`** draws ARKit's camera and our entities; CaptureKit's `DepthOverlayRenderer` builds the wireframe there with `UnlitMaterial`. `ARView.Environment.SceneUnderstanding.Options` gives occlusion and physics against the LiDAR mesh; `.showSceneUnderstanding` is the debug view.
- **`RealityView`** on iOS 18+ with `.camera(.spatialTracking)` and `SpatialTrackingSession` (anchors, plus `.occlusion`, `.shadow`, `.collision` and `.physics` from scene understanding): the SwiftUI way to put a model in the room. It doesn't hand us `ARMeshAnchor`s to draw, so the wireframe stays on `ARView`. Use it for "Check fit in AR" (05), where the part sits on the table at 1:1.
- **`RealityView` with the virtual camera** renders a model with no camera at all, in the Simulator too: the review's point cloud alternative, and the Capture lab's "replay a recording" view.
- **AR Quick Look** stays as it is (forge polish 12).

### Object Capture
- `ObjectCaptureSession` (states, `Feedback` such as `.objectTooClose`, `.movingTooFast`, `.environmentLowLight`, `numberOfShotsTaken`, `userCompletedScanPass`, `beginNewScanPassAfterFlip`) with `ObjectCaptureView(session:cameraFeedOverlay:)` and `.hideObjectReticle(_:)` (iOS 18), and `ObjectCapturePointCloudView` for the review (E7).
- **Its dial, box and coaching are Apple's views.** We never redraw them. Our overlays go into `cameraFeedOverlay`, and our coaching words map from its `Feedback`.
- `PhotogrammetrySession` builds the model on device (`.reduced`, forge 05).
- Needs a LiDAR device; check `ObjectCaptureSession.isSupported` at run time.

### VisionKit and Vision
- **`DataScannerViewController`** (text and barcodes, `regionOfInterest`, `isGuidanceEnabled`, `isHighlightingEnabled`, and our own views in `overlayContainerView`): the **caliper tool** in 05, reading a digital caliper's display. A12 and later; `isSupported` and `isAvailable` decide.
- **`ImageAnalysisInteraction`** for Live Text on a still, such as a photo of a label.
- **`VNDocumentCameraViewController`**: nothing planned uses it.
- **Vision** requests (the subject mask behind E2's object box) run on our frames, so they can also run on recordings.

### Simulator or device
| | Simulator | Device |
|---|---|---|
| AVFoundation capture | No cameras: discovery finds nothing | Yes |
| ARKit | `isSupported` is false for world tracking | A12 and later; depth and mesh with LiDAR |
| RealityKit | Renders with the virtual camera (`RealityView`, a non-AR `ARView`) | Yes, plus spatial tracking |
| Object Capture, `PhotogrammetrySession` | Not supported | LiDAR devices |
| VisionKit's scanner | Not supported | A12 and later |
| Vision on images | Runs | Runs |
| Camera Control, `onCameraCaptureEvent` | No hardware | Yes |

**LiDAR devices:** iPhone 12 Pro through 17 Pro (both sizes each year), and iPad Pro from the 2020 models (11-inch 2nd generation, 12.9-inch 4th generation) through the M4 and M5 models. No LiDAR: non-Pro iPhones, iPhone Air, the "e" models, iPad Air, iPad mini and iPad. The 2026 Pros: *check* at the first device pass. The app asks the hardware at run time either way (`CameraHardware` in CaptureKit), so the list only decides what we test on.

## 2. Components and patterns
### How a capture screen is layered
From the bottom up. Each layer has its own rules, and the Gallery can swap any one of them.
1. **The feed:** the camera, or a simulated feed in the Gallery. It's content: never tinted, filtered or themed.
2. **World overlays:** drawn in 3D by RealityKit (the mesh, the object's 3D box, pins, a part placed at 1:1). They live in CaptureKit; the kit owns only their look.
3. **Screen overlays:** SwiftUI over the feed (reticles, guide frames, coverage rings, callouts, the heat map, badges). Things from the world arrive as projected points. These are kit pieces.
4. **The control layer:** glass controls (rule 33): shutter, mode switch, zoom, HUD toggles, the hidden menus. Kit pieces.
5. **The system layer:** Camera Control's menus, Object Capture's own views, permission alerts. Apple draws them; we choose and mirror, never redraw (rules 1 and 14).

**The seam:** CaptureKit turns the world into values (`[CGPoint]` for an outline, two points and a reading for a callout, a coverage array, a tracking state, a pressure level). ForgeUI draws values. So the kit never imports ARKit, and the Gallery can feed the same views from sample data.

### Overlays
| Piece | What it is | Native recipe | Live source | Device needs | Priority |
|---|---|---|---|---|---|
| ★ **Coaching capsule** | One instruction at a time, the next step in words ("Move closer · 30 cm") | `Text` in a capsule with the overlay study's treatment; `contentTransition(.opacity)` between hints | Tracking reasons, Object Capture `Feedback`, our hints | Any | 0b |
| ★ **Guide frame and reticle** | Center crosshair, corner brackets, a target box for "put the part here" | `Shape`s stroked with the overlay look; animatable corners | Static, or the object's projected bounds | Any | 0b |
| ★ **Coverage ring** | Sides of the object covered so far (eight sides plus the top), thin sides marked | `Canvas` or sector `Shape`s, a `Gauge`-style value; numbers for VoiceOver | `PhotoCoverage`; Object Capture draws its own dial | Any; walk-around needs LiDAR | 0b |
| ★ **Measurement callout** | A line between two points, end dots, a capsule label ("84 mm · LiDAR ±8"), dashed when rough | `Path` between projected points, `Text` with `.monospacedDigit()` in a capsule, leader line | Raycasts or depth, projected with `ARCamera.projectPoint` | LiDAR for metric; planes only without | 0b |
| **Object outline and box** | The part in focus, its outline, corner dots, hidden edges dashed, the size line | `Path` from projected polygon and box corners | E2's subject mask plus depth (CaptureKit) | LiDAR | Create wave |
| **Focus and exposure mark** | The square where you tapped, a sun handle for the exposure drag, "AE/AF Lock" | `Rectangle().stroke`, a vertical `DragGesture`, a capsule label | `focusPointOfInterest`, `setExposureTargetBias` | Any back camera | Create wave |
| **Depth heat map and legend** | Depth as color over the feed, with a near-to-far legend and a confidence mark | `Image` from a colormapped depth map at an opacity; the legend as a `LinearGradient` bar with labels | `AVDepthData`, `ARFrame.sceneDepth` | LiDAR (rough on dual cameras) | 0b look, Create wave live |
| **Mesh look** | Wireframe bands by distance; dots on the object; nothing where unseen | Kit: a `CaptureOverlayLook` value. Gallery: a `Canvas` drawing of a projected sample mesh | `DepthOverlayRenderer` (RealityKit), mapped from the look | LiDAR | 0b look, Create wave renderer |
| **Status badges** | Macro, LiDAR ±, Low light, Warm phone, Subject held | Label with a symbol in a small capsule; symbol effects on change | Active lens, light, pressure, focus tracking | Any | 0b |
| **Last capture** | The latest photo's thumbnail, which zooms into its review | `Button` with an image, `matchedTransitionSource` and `.navigationTransition(.zoom)` | The capture's photos | Any | 0b |
| **Edge glow** | "AI working" around the frame | An animated angular-gradient stroke; a still border with Reduce Motion | Our AI calls | Any | 0b (overlay study) |
| Countdown, level | A self-timer; a horizon line | `Text` with `numericText`; a rotating line | A timer; Core Motion gravity or the ARKit camera | Any | Later |
| AR pins, a part at 1:1 | Labels on points in the room; "Check fit in AR" | Screen labels on projected anchors; `RealityView` with spatial tracking | ARKit anchors | A12+, better with LiDAR | Later (05) |

### Controls over the camera
| Piece | What it is | Native recipe | Live source | Priority |
|---|---|---|---|---|
| ★ **Shutter** | The one big target: photo, press and hold with progress, busy, disabled | `Button` with a kit style (a large circle, concentric ring), `sensoryFeedback(.impact)`, an accessibility label and action | `takePhoto`, plus Camera Control's click and the volume buttons through `onCameraCaptureEvent` | 0b |
| ★ **Mode switch** | Part · Scan today (D-45), or tools | Today: segmented `Picker` in a glass capsule. Also shown: Camera's swipe strip (`ScrollView` with `.scrollTargetBehavior(.viewAligned)` and `.scrollPosition`, swipe on the feed) | `CameraGoal` | 0b; Alex picks |
| ★ **Zoom dial** | 0.5×, 1×, 2× stops that become a wheel when dragged | Glass `Button`s; a `DragGesture` turning them into a ruler; `sensoryFeedback(.selection)` per stop | `videoZoomFactor`, the switch-over factors | 0b |
| ★ **HUD toggles** | Flash or torch, grid, units, mesh, depth view; filled symbol when on | `Toggle` with `.toggleStyle(.button)` in a `GlassEffectContainer`; `.symbolVariant(.fill)` when on | Session settings | 0b |
| ★ **Hidden menus** | Options that stay out of the way until asked for (below) | `Menu(primaryAction:)`, `.contextMenu`, an expanding glass row (`glassEffectID`) | Any setting | 0b |
| **Lens picker** | Macro · 1× · 2× · 5× | Segmented `Picker` in glass | E4 | Create wave |
| **Exposure drag** | Drag up or down beside the focus square | `DragGesture`, a sun symbol, a value label | `setExposureTargetBias` | Create wave |
| **Camera Control mirror** | Our HUD shows what the side button's menu set (lens, zoom, exposure), so both agree | Our own controls bound to the same value; the system's menu is never redrawn | `AVCaptureControl` actions | Create wave |
| **Tool tray** | Two tools each side of the shutter (D-45: Import, Measure, then the goal's own) | `HStack` of glass buttons around the shutter; landscape: a column | 05's `CameraTool` registry | 0b look, Create wave tools |

**Hidden menu controls,** shown as one family with four reveals. Every one also has a visible way in, because a long press alone can't be found (rule 43 and the gesture rule in Phase 0):
- **More in the HUD:** a `…` glass button opening a `Menu` with sections (Grid, Units, Mesh, Depth View, Recording). Grows from its button (rule 19).
- **Long press as a shortcut:** a long press on the mode switch or a lens opens its options (`.contextMenu`, or `Menu(primaryAction:)`, where a tap does the main thing and a long press opens the rest). The same options are in More.
- **A disclosure:** a chevron at the top that expands a row of secondary controls, as Camera does. The row morphs out of the chevron in a `GlassEffectContainer` with `glassEffectID`.
- **Camera Control's menus:** the system's, chosen in `addControl` (Lens as an `AVCaptureIndexPicker`, Zoom and Exposure as the system sliders). Its overlay sits over ours. While it's showing, our matching HUD control dims (`sessionControlsWillEnterFullscreenAppearance` hides our controls in the same region, and `sessionControlsWillExitFullscreenAppearance` brings them back).

### States
Each is an entry state, so the Gallery's state tabs and snapshots cover it.
| State | What the person sees | Source |
|---|---|---|
| ★ **Permission primer** | Before the system alert: what the camera is for, the privacy note (rule 26), Continue and Not Now. The flow template from Phase 0 | `AVCaptureDevice.authorizationStatus` |
| **Denied or restricted** | `ContentUnavailableView` with Open Settings, and the parts of Create that work without a camera (D-36) | The same |
| **No camera** | The Simulator, or a device without a back camera: the typing page and Import | `CameraHardware.none` |
| **No LiDAR** | The feature explains itself and offers the fallback (a credit card in the frame for scale, 05) | `CameraHardware.hasLiDAR` |
| **Starting, switching engine** | A short cross-fade, the controls disabled (D6) | `LiveCamera` |
| **Tracking limited** | Coaching per reason: initializing, move slower, more light, more detail | `ARCamera.TrackingState`, `ObjectCaptureSession.Tracking` |
| **Too close, too far, moving too fast, too dark** | Coaching capsule variants | Object Capture `Feedback`, our depth |
| **Low light** | A badge and a hint; the torch toggle suggested | `CameraReading.light`, iOS 27 noise reduction |
| **Warm phone or low battery** | A badge, the mesh off first (E8) | System pressure, `ProcessInfo.thermalState` |
| **Interrupted** | "Camera in use by another app", or a call; resumes on its own | `AVCaptureSession.interruptionReason` |
| **Busy** | Saving or building: the shutter disabled with progress | Ours |

### Combinations
- **Glass over a moving feed** is the hard case for contrast. The overlay study (below) decides the treatment, and the capture entries take it from one place (a `captureOverlay` style in ForgeUI), so changing it changes every capture piece.
- **Controls morph, not pop:** the HUD's toggles, More and the disclosure share one `GlassEffectContainer`, so the hidden row grows out of its button and merges back.
- **Sheets over a running camera:** a medium detent with `presentationBackgroundInteraction(.enabled)`, so the feed keeps running and the shutter stays reachable (the draft tray, a measurement's details). On iPad an inspector beside the feed.
- **Full screen** hides the HUD and the tab bar; a tap on the feed brings them back (D-45).
- **Rotation:** the layout stays put and the glyphs turn, as in Camera. On iPad and in landscape the tool tray becomes a column. The preview's rotation comes from `RotationCoordinator` or ARKit's `viewRotationAngle`.
- **Sizes:** an iPhone, an iPad, a folding iPhone open and closed. The Gallery's stage widths cover them (D-25).
- **Accessibility:** every gesture has a button or a VoiceOver action (Phase 0's rule): magic tap takes the photo, the zoom dial is adjustable, callouts read their value and tolerance. Reduce Motion: the dial and selection change at once, no edge glow motion. Increase Contrast and Reduce Transparency: solid dark capsules, thicker strokes (rule 45).

### Complexions on a camera screen
A complexion sets color, type and density (0b). Over a camera it reaches less, on purpose:
- **The feed is never themed.** No tint, filter or color grading. The picture is the evidence for a measurement.
- **Capture surfaces are always dark.** The control layer runs in the dark appearance whatever the app's appearance is, as Camera and Measure do. Light Mode over a feed would mean white glass over a bright room.
- **The accent appears only on selection:** the chosen mode, an active toggle, a locked focus. Everything else is white or vibrant. Camera's yellow is Camera's; ours is the theme's accent (rule 30).
- **Data colors stay apart (rule 32):** the depth heat map, confidence and tolerance use the data and heat-scale tokens, not the theme. Color is never the only cue (rule 42): rough readings are dashed and say "±".
- **Type:** the complexion's weight and width may reach the coaching capsule; decorative families (serif, rounded) don't reach live numbers. Numbers use monospaced digits so they don't jitter.
- **Density:** it changes spacing in sheets and panels, never the size of capture targets or the shutter.
- **Personal touches** (a printer's color and art) never reach capture.

These become a rule in [`ui-rules.md`](../ui-rules.md) (step 2).

## 3. How the Gallery shows them
### Simulated feeds
The Gallery never asks for the camera, in the Simulator or on a device. Its feeds:
- **Generated in code** (like ForgeUI's `Backdrop` landscapes, so snapshots are deterministic and need no assets):
  - a **desk scene:** a part on a table, drawn as shapes with light and shadow, its depth known exactly;
  - a **sample mesh:** the same scene as triangles, projected with a small pinhole camera into a `Canvas` wireframe, orbiting slowly (first frame only in snapshots);
  - a **depth heat map** of the scene, with a confidence mask;
  - **conditions** as filters on the generated scene: dim and noisy, overexposed, motion blur.
- **Recorded, our own:** short loops Alex records on his iPhone (a part on a desk, a workshop, a dim room), a few seconds each, metadata stripped, under about 5 MB in all, like the round-2 photos. Played with `AVPlayer` (AVFoundation playback, not capture). In snapshots and under `\.isGallerySnapshot`, the poster frame.
- **The seam with CaptureKit's recordings:** CaptureKit's frame recordings (`spec/camera-frames.schema.json`: images, depth, poses) are the source. A small script in `tools/capture/` turns one into the Gallery's form (a video, heat-map frames, and projected outline points as JSON), so the Gallery reads only media and JSON and never links CaptureKit.
- Never Apple's sample media or models, and never the private reference screenshots (D-23, D-63).

### In the Gallery
- **Backdrops:** `BackdropKind` gains **Camera** (the generated desk scene) and **Camera, dim**; the stage's backdrop menu offers them for every entry, so any piece can be judged over a feed.
- **Entries:** the pieces in §2 as kit entries in **Media & capture**, each with its variants, its states (§2's table) and its controls: tracking, light, distance, pressure, coverage, permission, LiDAR on or off, and Overlay (mesh, heat map, outline).
- **`native.camera-placeholder`** stays as the native recipe. The kit's **Capture screen** pattern is built from the pieces and shows them combined.
- **Scene 8, Capture,** runs the flow: primer, the camera with the chosen treatment, coaching, measuring with a callout, Use, the dial filling, the review.
- **Overlay study:** the five backdrops plus the two camera ones; capture's treatment is picked over the camera backdrops, at the worst frame for contrast.
- **On device,** the Gallery still runs only on simulated feeds.

### Live: the Capture lab
A second internal app target, **Capture Lab**, beside the Gallery. Like the Gallery it's never shipped.
- **It is the Gallery plus live feeds.** It builds the Gallery's sources and its own folder (`CaptureLab/Sources`), and links CaptureKit (and MeshKit through it). At launch it registers a **live feed provider** with the Gallery's root through the same kind of hook the Settings and Type lab use. Every capture entry then gets a Live switch on its stage: the real camera, LiDAR depth, ARKit tracking and CaptureKit's renderers, with the kit's overlays on top.
- **It's also where the device checks run** (D1–D7 in [`create-camera.md`](create-camera.md)): frame rate, heat, the engine switch, tolerance readouts, and the frame recorder, all as Developer pages.
- Its Info.plist carries the camera usage text, and it signs like the Gallery, with its own bundle id.
- It isn't the "camera app" in forge's [camera monitoring plan](https://github.com/h3ckman/forge/blob/main/docs/plans/camera-monitoring.md), which turns an old iPhone into a printer camera.

### Why not have the Gallery depend on CaptureKit
| | **A. Gallery depends on CaptureKit** | **B. A Capture lab target (recommended)** | **C. Live only in the app's Developer menu** |
|---|---|---|---|
| The Gallery's rule (ForgeUI and ForgeTokens only) | Broken: the Gallery would show things that aren't kit | Kept | Kept |
| Build time | The Gallery and its fast CI job (0c) also build CaptureKit and MeshKit, and link ARKit and RealityKit | Only the lab pays; the Gallery's CI job is unchanged | Nothing new |
| Simulator and snapshots | Device code compiles in but can't run; more `#if` and availability checks | Same snapshots as today | Same |
| Seeing the kit over a live camera | Yes | Yes, entry by entry | Only in Create's real screen, not piece by piece |
| Licenses (D-23) | Fine: CaptureKit and MeshKit are MPL-2.0, written from scratch; the Gallery is in this AGPL repo | Same | Same |
| Shared code | One target | The Gallery's sources compile into two apps; one hook is the only seam | None |

**B** keeps the Gallery small and honest about what the kit is, and still gives Alex a place to try every piece over the real camera. Its one cost is a second target and its scheme. If the lab turns out to be little used, its live switch can move into the app's Developer menu (C) without changing the kit.

## 4. Where it lands
**Phase 0b (the Gallery's patterns, in this repo):**
- The ★ pieces: coaching capsule, guide frame and reticle, coverage ring, measurement callout, status badges, last capture, shutter, mode switch (both kinds, for Alex to pick), zoom dial, HUD toggles, the hidden-menu family, and the tool tray's look.
- The capture states, and the camera permission primer (the flow template).
- The mesh look and heat-map legend as looks over the generated scene.
- The camera backdrops, the overlay study's capture treatment, and scene 8 on the generated feed.
- The capture rule in `ui-rules.md`.

**Phase 0c:** the capture entries in the generated checks: snapshots on the generated feed, audits, contrast over the worst camera frame, and an interaction test for every gesture's button.

**Create's polish wave (forge 05, Phase 2):**
- The Capture lab target and its live feed provider; the recordings and the script that makes the Gallery's feeds.
- CaptureKit maps the kit's `CaptureOverlayLook` onto `DepthOverlayStyle` and the object box, so the RealityKit renderers wear the kit's look.
- The live pieces: object outline and box, focus and exposure, lens picker, Camera Control mirror, the heat map live.
- The caliper tool on `DataScannerViewController`, its highlights as kit callouts.
- Create's camera rebuilt from the pieces through 05's `CameraTool` registry; device checks D2 and D4–D7.

**Later:** Check fit in AR (`RealityView` with spatial tracking), object tracking with `.referenceobject`, the Lock Screen camera, AR pins, countdown and level.

## Steps, in order
| # | Step | Issue | State |
|---|---|---|---|
| 1 | Alex reads this plan and settles the decisions below | [#233](https://github.com/h3ckman/forge-ios/issues/233) | not started |
| 2 | 0b: the capture rule in `ui-rules.md`, and the camera backdrops (generated desk scene, dim) | to open (1) | not started |
| 3 | 0b: the overlay pieces and the mesh and heat-map looks, as kit entries | to open (2) | not started |
| 4 | 0b: the control pieces and the hidden-menu family | to open (3) | not started |
| 5 | 0b: the capture states and the camera permission primer | to open (4) | not started |
| 6 | 0b: the overlay study's capture treatment, then scene 8 on the generated feed | to open (5) | not started |
| 7 | 0c: capture entries in the generated checks | with 0c's issue | not started |
| 8 | Create wave: Alex records the sample clips and frames; the script that makes the Gallery's feeds | to open (6) | not started |
| 9 | Create wave: the Capture lab target and its live feed provider | to open (7) | not started |
| 10 | Create wave: the kit's looks on CaptureKit's renderers; the live pieces; the Camera Control mirror | to open (8), (9) | not started |
| 11 | Create wave: the caliper tool on VisionKit's scanner | to open (10) | not started |
| 12 | Later: Check fit in AR, object tracking | to open (11) | not started |

Steps 2–6 can run as helpers inside the 0b session (disjoint files: rules and backdrops, overlays, controls, states). Steps 9 and 10 follow 05's split of `CreateView`.

### Issues to open
Titles only; each is opened when its step starts (track-work).
1. UI rules: capture surfaces (dark, neutral feed, accent only on selection, data colors apart)
2. Gallery 0b: capture overlays in the kit (coaching capsule, reticle, coverage ring, measurement callout, badges, mesh and heat-map looks)
3. Gallery 0b: capture controls in the kit (shutter, mode switch, zoom dial, HUD toggles, hidden menus, tool tray)
4. Gallery 0b: camera states and the camera permission primer
5. Gallery 0b: camera backdrops, the overlay study's capture treatment, and the Capture scene
6. Sample camera clips and frames, and the script that makes the Gallery's feeds from them
7. Capture lab: an internal app with the Gallery's capture entries over the live camera, depth and ARKit
8. Create: CaptureKit's mesh and object box wear the kit's capture look
9. Create: focus and exposure, the lens picker and the Camera Control mirror from the kit
10. Create: read a caliper's display with VisionKit's data scanner
11. Later: check a part's fit in AR (RealityView spatial tracking, object tracking)

## Decisions for Alex
1. **Live capture: a separate Capture lab target (recommended),** or the Gallery depends on CaptureKit, or live only in the app's Developer menu (§3's table).
2. **Capture surfaces always dark (recommended),** or following the app's appearance.
3. **The accent on capture selection only (recommended),** or white everywhere, as Measure does.
4. **The mode switch:** the segmented control in a glass capsule (D-45 today), or Camera's swipe strip. Both go in the Gallery, to pick at checkpoint 0b.
5. **Hidden menus:** More in the HUD plus long press as a shortcut (recommended), the top disclosure, or both.
6. **Sample clips:** Alex records three or four short loops and one frame recording on his iPhone (Claude runs nothing on it).

## How we'll know it's done
- In the Gallery, in the Simulator, every piece in §2 marked 0b has an entry with its variants and states over the camera backdrops, and their snapshots are recorded.
- Scene 8 runs the capture flow on the generated feed, with the overlay study's treatment.
- `ui-rules.md` has the capture rule, and the capture entries cite it.
- The Gallery still depends only on ForgeUI and ForgeTokens.
- In the Capture lab on Alex's iPhone, each capture entry's Live switch shows it over the real camera, with the mesh and depth on a LiDAR phone.
- Create's camera is built only from these pieces (05's done list).

<!-- When it's finished: set **Status:** done (<date>), add the line below, move anything lasting into a decision or a kept-current doc, and move this file to docs/plans/done/ (git mv). Never delete a plan. -->
<!-- **Outcome:** <what landed, what didn't, where it lives now> -->
