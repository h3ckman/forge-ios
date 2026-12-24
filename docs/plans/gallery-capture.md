# Plan: camera, depth and AR in the Gallery and the kit ([h3ckman/forge-ios#233](https://github.com/h3ckman/forge-ios/issues/233))

**Status:** Active: Alex settled the decisions on 2026-12-15, and 0b's pieces are built for checkpoint 0b · **Updated:** 2026-12-15 · **Part of:** forge's polish pass: [Phase 0](https://github.com/h3ckman/forge/blob/main/docs/plans/done/ui-overhaul/00-phase-0.md) (0b's patterns, overlay study and Capture scene) and [05 Create](https://github.com/h3ckman/forge/blob/main/docs/plans/done/ui-overhaul/05-create.md); builds on [`create-camera.md`](create-camera.md) and the [Gallery](../ui/gallery.md)

**Goal:** every piece a camera screen is made of (overlays over the feed, controls over the overlays, the states a camera can be in, and how a theme reaches it) is a kit piece with a Gallery entry. The Gallery shows them over a marked placeholder where the camera sits, or over a feed generated in code, so they work in the Simulator and in snapshots; there's no live camera in the Gallery yet (Alex, 2026-12-15). Create's camera is then rebuilt from those pieces in its polish wave.

**Why:**
- Alex asked (2026-12-15) about camera-specific components and their combinations and complexions; overlays, control overlays and hidden menus; how an app engages the camera and LiDAR, mesh overlays included; and whether that gets into ARKit.
- Create's camera is the most custom screen we have: it already uses ARKit, AVFoundation, RealityKit, Vision and Object Capture ([`create-camera.md`](create-camera.md), E0–E8), but none of its look lives in the kit. It's `CreateView` plus CaptureKit's renderers (forge's 05 audit).
- The Gallery today has one capture entry, `native.camera-placeholder` (a shutter, a mode strip, a dial and a hint over a dark backdrop). Phase 0 asks for more: the overlay study picks a camera treatment, and scene 8 is Capture. The Gallery's rule is that it depends only on ForgeUI and ForgeTokens, which can't show a live camera.

**The short answer to "does it get into ARKit?":** yes for the app, no for the kit and the Gallery.
- The app already runs ARKit for Part's depth, mesh and measuring, and Object Capture for Scan (D-45).
- The kit stays SwiftUI-only. Anything that lives in the world (the mesh, a 3D box, a pin) reaches the kit as **points already projected onto the screen**, or as a **look** (colors, widths, opacities) that CaptureKit's RealityKit renderer applies. ARKit and RealityKit stay inside CaptureKit.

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
- **`RealityView` with the virtual camera** renders a model with no camera at all, in the Simulator too: the review's point cloud alternative, and a "replay a recording" view if live capture gets a tool of its own (§3).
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

**The seam:** CaptureKit turns the world into values (`[CGPoint]` for an outline, two points and a reading for a callout, a coverage array, a tracking state, a pressure level). ForgeUI draws values. So the kit never imports ARKit, and the Gallery can feed the same views from sample data. In the kit the seam is `CaptureViewpoint` and `CaptureScene.project(_:from:in:)`: CaptureKit fills a viewpoint from ARKit's camera; the Gallery moves a small pinhole camera around its generated desk, and every overlay lands on the bin through the same projection.

### Overlays
| Piece | What it is | Native recipe | Live source | Device needs | Priority |
|---|---|---|---|---|---|
| ★ **Coaching capsule** | One instruction at a time, the next step in words ("Move closer · 30 cm") | `Text` in a capsule with the overlay study's treatment; `contentTransition(.opacity)` between hints | Tracking reasons, Object Capture `Feedback`, our hints | Any | 0b |
| ★ **Guide frame and reticle** | Center crosshair, corner brackets, a target box for "put the part here" | `Shape`s stroked with the overlay look; animatable corners | Static, or the object's projected bounds | Any | 0b |
| ★ **Coverage ring** | Sides of the object covered so far (eight sides plus the top), thin sides marked | `Canvas` or sector `Shape`s, a `Gauge`-style value; numbers for VoiceOver | `PhotoCoverage`; Object Capture draws its own dial | Any; walk-around needs LiDAR | 0b |
| ★ **Measurement callout** | A line between two points, end dots, a capsule label ("84 mm · LiDAR ±8"), dashed when rough | `Path` between projected points, `Text` with `.monospacedDigit()` in a capsule, leader line | Raycasts or depth, projected with `ARCamera.projectPoint` | LiDAR for metric; planes only without | 0b |
| **Object outline and box** | The part in focus, its outline, corner dots, hidden edges dashed, the size line | `Path` from projected polygon and box corners | E2's subject mask plus depth (CaptureKit) | LiDAR | 0b box (`CaptureBoundingBox`); outline in the Create wave |
| **Focus and exposure mark** | The square where you tapped, a sun handle for the exposure drag, "AE/AF Lock" | `Rectangle().stroke`, a vertical `DragGesture`, a capsule label | `focusPointOfInterest`, `setExposureTargetBias` | Any back camera | 0b look (`FocusExposureOverlay`, `CaptureFocusMark`); live in the Create wave |
| **Depth heat map and legend** | Depth as color over the feed, with a near-to-far legend and a confidence mark | `Image` from a colormapped depth map at an opacity; the legend as a `LinearGradient` bar with labels | `AVDepthData`, `ARFrame.sceneDepth` | LiDAR (rough on dual cameras) | 0b look, Create wave live |
| **Mesh look** | Wireframe bands by distance; dots on the object; nothing where unseen | Kit: a `CaptureOverlayLook` value. Gallery: a `Canvas` drawing of a projected sample mesh | `DepthOverlayRenderer` (RealityKit), mapped from the look | LiDAR | 0b look, Create wave renderer |
| **Status badges** | Macro, LiDAR ±, Low light, Warm phone, Subject held | Label with a symbol in a small capsule; symbol effects on change | Active lens, light, pressure, focus tracking | Any | 0b |
| **Last capture** | The latest photo's thumbnail, which zooms into its review | `Button` with an image, `matchedTransitionSource` and `.navigationTransition(.zoom)` | The capture's photos | Any | 0b |
| **Edge glow** | "AI working" around the frame | An animated angular-gradient stroke; a still border with Reduce Motion | Our AI calls | Any | 0b (overlay study) |
| Countdown, level | A self-timer; a horizon line | `Text` with `numericText`; a rotating line | A timer; Core Motion gravity or the ARKit camera | Any | 0b look (`CaptureCountdown`, `CaptureLevel`) |
| AR pins, a part at 1:1 | Labels on points in the room; "Check fit in AR" | Screen labels on projected anchors; `RealityView` with spatial tracking | ARKit anchors | A12+, better with LiDAR | 0b pins (`CapturePinsOverlay`); the part at 1:1 later (05) |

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

**Hidden menu controls,** shown as one family with four reveals. Every one also has a visible way in, because a long press alone can't be found (rule 43 and the gesture rule in Phase 0). Alex (2026-12-15): "Do both as different options, variants of overlay controls / menus", so More with long press and the top disclosure are two variants of `kit.capture-hidden-menus`, picked at checkpoint 0b:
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

### The look on a camera screen
Ember was picked at checkpoint 0b ([#256](https://github.com/h3ckman/forge-ios/issues/256)): one look, the app's accent with iOS's type and density. Over a camera it reaches less, on purpose:
- **The feed is never themed.** No tint, filter or color grading. The picture is the evidence for a measurement.
- **Capture surfaces are always dark.** The control layer runs in the dark appearance whatever the app's appearance is, as Camera and Measure do. Light Mode over a feed would mean white glass over a bright room.
- **The accent appears only on selection:** the chosen mode, an active toggle, a locked focus. Everything else is white or vibrant. Camera's yellow is Camera's; ours is the theme's accent (rule 30).
- **Data colors stay apart (rule 32):** the depth heat map, confidence and tolerance use the data and heat-scale tokens, not the theme. Color is never the only cue (rule 42): rough readings are dashed and say "±".
- **Type:** the app's text styles reach the coaching capsule; decorative families (serif, rounded) don't reach live numbers. Numbers use monospaced digits so they don't jitter.
- **Density:** it changes spacing in sheets and panels, never the size of capture targets or the shutter.
- **Personal touches** (a printer's color and art) never reach capture.

These are [UI-48](../conventions/ui-style.md#48-capture-surfaces-are-dark), "Capture surfaces are dark", which every capture entry cites.

## 3. How the Gallery shows them
### Feeds: a placeholder and a generated scene
The Gallery never asks for the camera, in the Simulator or on a device. Alex (2026-12-15): "Keep design principles, overlay controls, menus in Gallery and just put placeholders for where/how the camera would sit underneath. We don't have to have a live camera (yet)." So every capture entry has a **Feed** control:
- **Desk** (the default): `CaptureFeed`, generated in code, so snapshots are deterministic and need no assets. A printed storage bin (84 × 42 × 35 mm) on a cutting mat on an oak desk under a window's light, drawn through a small pinhole camera (`CaptureViewpoint`), with sensor grain. It drifts like a phone in the hand, or walks around the bin, and the overlays follow through `CaptureScene.project`. Its conditions (dim, too bright, motion blur) are what the coaching and state entries react to, and it draws the **mesh** and **depth** looks from the scene's exact geometry (`CaptureFeed(overlay:)`, `CaptureMeshLook`, `DepthLegend`).
- **Dim Room:** the same desk, dark and grainy.
- **Placeholder:** `CameraPlaceholder`, a neutral dark field with a dashed frame that says plainly "The camera sits here", for judging the pieces with nothing behind them.
- **Printer:** the glass session's `PrintFeed`, for a phone pointed at a printer.

**Recorded loops are optional, later.** Alex can record short loops on his iPhone (a part on a desk, a workshop, a dim room; a few seconds each, metadata stripped, under about 5 MB in all) when real footage would help; played with `AVPlayer` (playback, not capture), with the poster frame in snapshots. A small script in `tools/capture/` could then turn CaptureKit's frame recordings (`spec/camera-frames.schema.json`) into the Gallery's form (a video, heat-map frames, projected outline points as JSON), so the Gallery reads only media and JSON and never links CaptureKit. Never Apple's sample media or models, and never the private reference screenshots (D-23, D-63).

### In the Gallery
Twenty entries in **Media & capture** (`Gallery/Sources/Entries/Patterns/Capture/`), each with its variants, states and controls, citing rule 48:
- **Overlays:** Coaching Capsule, Guide Frame and Reticle, Coverage Ring, Measurement Callouts, AR Pins, Bounding Box, Countdown, Level, Focus and Exposure, Status Badges, Mesh and Depth Looks.
- **Controls:** Shutter (photo, hold for a series, saving), Mode Switch (both candidates), Zoom Dial, HUD Toggles, Hidden Menus (both candidates), Tool Tray (portrait and landscape).
- **States:** Capture States (starting, tracking limited, low light, warm phone, interrupted, saving, no LiDAR with the card fallback, no camera, camera off) and the Camera Permission Primer (the flow template, `WhatsNewSheet`, with the privacy note, rule 26; Continue hands over to a marked placeholder where iOS's own alert appears, which we never draw).
- **Capture Screen:** the pieces together, with the mode switch and the hidden menus as controls, to compare the candidates in place.
- **`native.camera-placeholder`** stays as the native recipe.
- **Scene 8, Capture,** and the overlay study's capture treatment are the coordinator's (step 6).

### Live capture: later
There's no Capture lab target and no CaptureKit dependency for now (Alex, 2026-12-15). The kit stays honest about what it is: the Gallery depends only on ForgeUI and ForgeTokens, and the pieces take projected points and plain values, so they work over the real camera unchanged. When live capture is wanted, the choice is between a separate internal app that builds the Gallery's sources plus CaptureKit and registers a live feed for every capture entry, and a live switch in the app's Developer menu; the device checks (D1–D7 in [`create-camera.md`](create-camera.md)) would run there.

## 4. Where it lands
**Phase 0b (this repo, built 2026-12-15, Alex reviews at checkpoint 0b):**
- ForgeUI `Patterns/Capture/`: the overlays (`CoachingCapsule`, `GuideFrame`, `CoverageRing`, `MeasurementCallout`, `CapturePinsOverlay`, `CaptureBoundingBox`, `CaptureCountdown`, `CaptureLevel`, `CaptureFocusMark`, `CaptureBadge`, `CaptureGrid`), the controls (`CaptureTopBar`, `CaptureShutter`, `CaptureModeStrip`, `CaptureMoreMenu`, `CaptureDisclosure`, `CaptureToolTray`, `LastCaptureButton`), and the surface (`captureSurface()`, `CameraPlaceholder`, `CaptureFeed`, `CaptureViewpoint`, `CaptureScene`, `CaptureMeshLook`, `DepthLegend`). Each extends iOS's own control where one exists (forge's "extend native before building custom", Alex 2026-12-15): the shutter is a `Button` in `ShutterButtonStyle` or `HoldShutterButtonStyle` with a `ProgressView` ring (`.progressViewStyle(.ring(track: false))`); the countdown, coverage ring and level are `Gauge`s in `RingGaugeStyle`, `CoverageGaugeStyle` and `LevelGaugeStyle`; the top disclosure is a `DisclosureGroup` in `GlassDisclosureGroupStyle`; coaching and badges are `Label`s in `.coaching(_:)` and `.captureBadge(_:)`; the placeholder is a `ContentUnavailableView`. What's drawn from scratch is what iOS has no control for: marks on the picture (guide frame, callout lines, pin leaders, box edges, focus marks), the mode strip (a `ScrollView`, since `PickerStyle` can't be adopted outside SwiftUI), the depth legend's swatch and the generated feed. The zoom dial, HUD toggles, focus and exposure gesture, segmented mode switch and swiping between modes are the glass and media pieces (`ZoomDial`, `.toggleStyle(.glass)`, `FocusExposureOverlay`, `FloatingModeSwitch`, `swipesBetweenModes`), shared with the printer's camera and the plate.
- The twenty Gallery entries above, `kit.capture-top-bar` (the top bar and grid), and rule 48.
- Scene 8 (`scene.capture`) on the generated feed, with the study's capture treatment: scrims top and bottom under white words and glass controls (step 6). Not done: camera backdrops in `BackdropKind`, only if the coordinator wants `CaptureFeed` offered for every entry.

**Phase 0c:** the capture entries in the generated checks: snapshots on the generated feed, audits, contrast over the worst frame (Dim Room, and Bright under the coaching), and an interaction test for every gesture's button.

**Create's polish wave (forge 05, Phase 2):**
- CaptureKit maps `CaptureMeshLook` onto `DepthOverlayStyle` and the object box, so the RealityKit renderers wear the kit's look, and fills a `CaptureViewpoint` from ARKit's camera.
- The live pieces: object outline, focus and exposure on the real device, lens picker, Camera Control mirror, the depth map live.
- The caliper tool on `DataScannerViewController`, its highlights as kit callouts.
- Create's camera rebuilt from the pieces through 05's `CameraTool` registry; device checks D2 and D4–D7.

**Later:** live capture in a tool of its own (§3), recorded sample loops if wanted, Check fit in AR (`RealityView` with spatial tracking), object tracking with `.referenceobject`, the Lock Screen camera.

## Steps, in order
| # | Step | Issue | State |
|---|---|---|---|
| 1 | Alex reads this plan and settles the decisions below | [#233](https://github.com/h3ckman/forge-ios/issues/233) | done (2026-12-15) |
| 2 | 0b: the capture rule in `conventions/ui.md` (rule 48), the generated desk feed and the camera placeholder | [#234](https://github.com/h3ckman/forge-ios/issues/234) | done, for review at checkpoint 0b |
| 3 | 0b: the overlay pieces and the mesh and depth looks, as kit entries | [#234](https://github.com/h3ckman/forge-ios/issues/234) | done, for review at checkpoint 0b |
| 4 | 0b: the control pieces, both mode switches and both hidden-menu reveals | [#234](https://github.com/h3ckman/forge-ios/issues/234) | done, for review at checkpoint 0b |
| 5 | 0b: the capture states, the camera permission primer and the capture screen | [#234](https://github.com/h3ckman/forge-ios/issues/234) | done, for review at checkpoint 0b |
| 6 | 0b: the overlay study's capture treatment, then scene 8 on the generated feed | [#234](https://github.com/h3ckman/forge-ios/issues/234) | done 2026-12-15: the camera takes scrims (`OverlayMedia.camera.recommended`), drawn over the capture feed in the study and in `scene.capture` |
| 7 | Checkpoint 0b: Alex picks the mode switch and the hidden-menu reveal | [#234](https://github.com/h3ckman/forge-ios/issues/234) | not started |
| 8 | 0c: capture entries in the generated checks | with 0c's issue | not started |
| 9 | Create wave: the kit's looks on CaptureKit's renderers; the live pieces; the Camera Control mirror | to open (1), (2) | not started |
| 10 | Create wave: the caliper tool on VisionKit's scanner | to open (3) | not started |
| 11 | Later, if wanted: recorded sample loops and the script that makes the Gallery's feeds from them | to open when wanted | not started |
| 12 | Later: live capture (a tool of its own or the Developer menu), Check fit in AR, object tracking | to open (4) | not started |

### Issues to open
Titles only; each is opened when its step starts (track-work).
1. Create: CaptureKit's mesh and object box wear the kit's capture look
2. Create: focus and exposure, the lens picker and the Camera Control mirror from the kit
3. Create: read a caliper's display with VisionKit's data scanner
4. Later: check a part's fit in AR (RealityView spatial tracking, object tracking)

## Decisions (Alex, 2026-12-15)
1. **Live capture:** none for now. "Keep design principles, overlay controls, menus in Gallery and just put placeholders for where/how the camera would sit underneath. We don't have to have a live camera (yet)." No Capture lab target and no CaptureKit dependency; the pieces sit over a marked placeholder or a generated feed.
2. **Capture surfaces:** always dark (rule 48).
3. **The accent:** on capture selection only (rule 48).
4. **Hidden menus:** "Do both as different options, variants of overlay controls / menus": More with long press, and the top disclosure, as variants; checkpoint 0b picks one.
5. **The mode switch:** both as variants, picked at checkpoint 0b: the segmented control in a glass capsule, and Camera's swipe strip.
6. **Sample clips:** none needed now; the feeds are generated. Alex can record real loops later (§3).

## How we'll know it's done
- In the Gallery, in the Simulator, every piece in §2 marked 0b has an entry with its variants and states over the generated feed, and their snapshots are recorded.
- Alex has picked the mode switch and the hidden-menu reveal at checkpoint 0b, and the loser is removed.
- Scene 8 runs the capture flow on the generated feed, with the overlay study's treatment.
- `conventions/ui.md` has the capture rule (48), and the capture entries cite it.
- The Gallery still depends only on ForgeUI and ForgeTokens.
- Create's camera is built only from these pieces (05's done list).

<!-- When it's finished: set **Status:** done (<date>), add the line below, move anything lasting into a decision or a kept-current doc, and move this file to docs/plans/done/ (git mv). Never delete a plan. -->
<!-- **Outcome:** <what landed, what didn't, where it lives now> -->
