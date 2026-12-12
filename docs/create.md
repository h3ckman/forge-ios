# Create: camera first, every source fused

_Status: first version built (forge D-45, [forge-ios#17](https://github.com/h3ckman/forge-ios/issues/17)), 2026-12-10. Shared plan in `forge`: `docs/decisions/D-45-create-camera-first-fused-capture.md`, `docs/scanning.md`, `docs/design-pipeline.md`. UX review: forge `docs/research/ux-landscape.md`, "Create: camera first"._

The Create tab opens to a live camera, kept mostly clear like Apple's Camera and Measure ([#63](https://github.com/h3ckman/forge-ios/issues/63)). A part can start from words, a few numbers, photos, a LiDAR measurement, an Object Capture walk-around, or a file, in any combination, and every dimension shows where its number came from.

## Where it's going (decided 2026-12-12)
Forge D-45's 2026-12-12 update replaces the five modes below (forge [#98](https://github.com/h3ckman/forge/pull/98); plan [`plans/navigation-rework.md`](plans/navigation-rework.md) §5 and §7; mockups [`mockups/navigation-rework/`](mockups/navigation-rework/README.md)):
- **Two goals, Part · Scan.** Part is a part made to fit (words, measurements, typed numbers, photos and AI all optional); Scan is a copy of an object's shape. The AI level is per capture.
- **A typing page** that Create opens to until the camera is first used, so camera permission is asked only when someone chooses the camera; *Camera* and *Type* switch between the two.
- **The camera page:** the describe field, *PART · SCAN*, a three-button capture bar and the tab bar (no current-print bar); full screen hides the rest; one hint at a time.
- **Depth you can see:** a light mesh, an outline and 3D box with a live LiDAR size, depth kept in Scan's photos, macro and lens switching, Camera Control. Its own plan when the work starts; it needs device checks.
- **A review before building a model:** point cloud or photo positions, coverage, size, then *Make a Model*, *Another Pass* or *Add Photos*.

The rest of this page describes Create as it's built today.

## Modes and AI (D-45 update, 2026-12-11)
A **mode picker** sits above the capture bar: a segmented control when it fits, a menu otherwise (larger text, a phone on its side); swiping across the camera also changes mode. Each mode changes the line above the picker, its section at the top of the panel, and the capture bar; underneath, it mostly changes what the assistant will be told and asks.

| Mode | Panel section | Capture bar | AI default | Works without AI |
|---|---|---|---|---|
| **Measure** | "Next: …" with the template's dimensions as a checklist | Import · Type · **+** (adds a LiDAR point; types without LiDAR) · Photo | Off | Yes |
| **Scan** | Tips for a good scan | Import · Measure · shutter · Walk around (Object Capture) | Off | Yes |
| **Describe** | The describe field; it pulls up into a chat sheet | Import · Type · shutter · Questions | Lead | Yes: fixed guided questions (what it is, then the dimensions that matter, one at a time; numbers land as typed readings) |
| **Hybrid** (default) | Describe field, prompts, a note that AI fills gaps once available | Import · Measure · shutter · Walk around · Type | Help | Yes: every tool, without filling |
| **Custom** | Fields for each dimension | Import · Type · shutter · All | Off | Yes (templates come with on-device design, D-09) |

**AI control:** the chip at the top left shows the level ("AI Off") and opens the panel, where *Off · Help · Lead* are list rows with what each does (an opaque list reads better over the camera than a menu). Per mode, the person's choice kept per mode, capped by the **tier**: no AI → Off; on-device AI (Apple's model) → up to Help; cloud AI (opt-in, later a subscription) → Lead. Steps above the tier show disabled with what they need. The tier comes from Settings › AI (`AIServices.tier`, [`ai.md`](ai.md)): Apple's on-device model when Apple Intelligence is on, Lead with the person's own Claude key, Off when neither is ready. The cap per tier (Help on device, Lead in the cloud) is a first proposal: easy to change once the on-device model is tried.

**Help in Hybrid:** *Suggest a template* asks the chosen model for a template and its values (`create.fill-template`, [`ai.md`](ai.md)); the person keeps what they want, and the lengths AI chose enter the capture as AI-inferred readings naming the model.

**AI is always labelled:** a reading AI produced or changed carries `ai: true` in `capture.json` and an **AI** mark beside its source badge ("6.0 mm, AI-inferred"; "41.0 mm, LiDAR ±2 mm, AI-corrected"). AI-touched readings rank below anything measured by the person or a sensor. The capture also records its mode and AI level.

## The screen

```
iPhone (compact)                          iPad (regular)
┌──────────────────────────────┐          ┌───────────────────────────────┬──────────────┐
│ Create            ⚙︎  ☰  Save │          │ Create                        │ Hybrid       │
│ [AI Help] [More light] [3 photos]       │ [AI Help] [3 photos] [32 cm]  │ Description  │
│                              │          │                               │ AI in mode   │
│          live camera         │          │          live camera          │ Dimensions   │
│              ⊕               │          │              ⊕                │  Width 42.1  │
│                              │          │                               │  LiDAR ±8 mm │
│ [≡ Describe the part      ⌃] │          │                               │ Still wanted │
│ [Measure|Scan|Describe|Hybrid|Custom]   │  [Measure|Scan|Describe|…]    │ Photos       │
│  Import Measure ◯  Type      │          │   Import Measure ◯ Type       │ Save         │
└──────────────────────────────┘          └───────────────────────────────┴──────────────┘
```

Over the camera there are only four things: **one status row** at the top, **one line** on where the mode stands (tap it for the panel; hidden while the panel is a column beside the camera), the **mode picker**, and the **capture bar**. Everything else is in **the panel**: a sheet with an opaque background on narrow windows, the inspector column on wide ones.

- **Camera** (`CaptureKit.LiveCamera`): ARKit with scene depth on LiDAR devices; AVFoundation preview and full-resolution photos otherwise; a placeholder in the Simulator, without a camera, or with camera access off. Describing, typing measurements and importing work in every case (D-36). Underneath, one engine at a time (see *Camera engines* below).
- **Status along the top:** the AI chip, hints only when something needs fixing (more light, move closer or back, hold steady, more sides), the photo count, the LiDAR distance to what's in the middle, and angles covered (twelve 30° sides around the object, from where each photo was taken). One line, never truncated: when it doesn't fit, the counts drop first, then all but the most important hint.
- **Describe** (type, or dictate with the keyboard's microphone), in the panel: starter chips while empty ("Hook", "Box with a lid"; they wrap, never cut off), then **prompts for the dimensions that matter**, picked from the description's words (hole diameter, size of what it holds, screw spacing, thickness it mounts on, inside width, then overall width, depth and height). The on-device model takes over this choice later (D-09).
- **Capture bar** (Hybrid; other modes above): Import (hold for "Start with a test cube"; both open the Workspace as before), Measure, the shutter, Walk around (Object Capture, where `ObjectCaptureSession.isSupported`), Type a number. In compact height (a phone in landscape) the mode menu and an icon-only bar stand on the trailing edge, the status row and the mode's line on the leading edge, clear of the floating tab bar.
- **The panel** (`CaptureDetails` with `ModeSection` first): `.inspector`, a column on expanded and large windows (open by default there) and a sheet on narrow ones. The mode's section, the description, *AI in this mode*, dimensions with their badges, "Still wanted" rows to type values straight in, photos, Save. Every sheet over the camera (the panel, naming a measurement, Describe's questions, a template suggestion) has an opaque system background.

## Camera engines and recorded frames
_Built for [forge-ios#148](https://github.com/h3ckman/forge-ios/issues/148) (E0 of [`plans/create-camera.md`](plans/create-camera.md)), 2026-12-12._

`LiveCamera` is a front over one `CameraEngine` at a time, picked by the **goal and the device** (`CameraEngineKind.for(goal:hardware:)`):

| Goal | With LiDAR | Without LiDAR |
|---|---|---|
| `part` (the default, today's behaviour) | `ARCamera` (ARKit, backend `.lidar`) | `PhotoCamera` (AVFoundation, `.camera`) |
| `scan` | `PhotoCamera` | `PhotoCamera` |
| `walkAround` | Object Capture: the live camera stops while the walk-around flow runs it | `PhotoCamera` (photos by hand) |

`LiveCamera(goal:)` or `setGoal(_:)` chooses; a switch stops the running engine and waits until it lets go of the camera before the next starts (starts, stops and switches run one after another), and coverage and the photo count carry over. The preview swaps its view with the engine. `currentEngine` gives the engine itself for what only it does (ARKit's frames, later AVFoundation's lenses). The API the Create screen uses is unchanged.

**Without a camera:** `FakeCameraEngine` plays `CameraFrame`s (image, depth with confidence, intrinsics, pose, time) and measures with the same unprojection as ARKit (`Measuring.unproject`). `SyntheticFrames.orbit()` makes them in code: an 84 × 78 × 45 mm box on a checked table, the camera circling it. Tests and previews use `LiveCamera(engine: FakeCameraEngine())`; the Simulator has no camera.

**Recorded frames** (format [`spec/camera-frames.schema.json`](../spec/camera-frames.schema.json)): a folder with `recording.json` (per frame: time, image size, intrinsics, pose, file names) and `frames/`: the image as HEIC (sensor orientation, no metadata), depth as a 16-bit PNG in tenths of a millimeter, confidence as an 8-bit PNG. `FrameRecording(contentsOf:)` reads one for the fake engine; `FrameRecordingWriter` writes one.

**Recording your own parts (debug builds, a LiDAR iPhone or iPad):**
1. Build and run the Debug configuration from Xcode on the device.
2. Settings (the toolbar button) › Developer › **Record Camera Frames**. Allow the camera.
3. Pick 10, 30 or 60 seconds, point at the part on a table, tap **Record**, and move slowly round it at 20–40 cm. Ten frames a second; *Stop* ends early and keeps what's recorded.
4. The recording lands in *Files › On My iPhone › Thingforge › Frame Recordings › <date and time>*. Hand it over with **Share** (AirDrop the folder), or in Files long-press the folder › *Compress* and AirDrop the zip, or copy it from Finder with the phone connected (*Files* tab › Thingforge). Note each part's caliper sizes alongside.

Recordings go in the repo like the round-2 photos, metadata already stripped; until there are some, the fake engine runs on synthetic frames.

## Measuring
Like Apple's Measure: a reticle in the middle and the shutter turns into **+**; tapping the view also places a point. Two points make a length. Each point is the LiDAR depth under it unprojected with the camera's intrinsics (`Measuring.unproject`), so the number comes from depth, not from plane estimates. Without LiDAR, Measure opens the typed entry and says why: Forge doesn't offer a number it can't stand behind.

**Tolerance:** ±(5 mm + 1 % of the distance from the camera), doubled when either point's depth confidence isn't high, rounded up to whole millimeters. Deliberately wide (published tests of phone LiDAR find about a centimeter of error at arm's length); forge spike S2 replaces it with measured figures.

**Too uncertain to use:** a sensor reading whose tolerance is more than a fifth of its value (`Measuring.maximumRelativeTolerance`) can't tell a fit from a miss: 23.7 mm ±10 mm (the first device test) says little more than "two or three centimeters". With a 5 mm floor, LiDAR can't measure anything under about 25 mm usefully at any distance. Naming such a measurement says so in plain words and offers a field for the calipers' value; the reading is kept but marked orange with "Too uncertain to use", and its dimension stays under *Still wanted*.

## Fused dimensions (the data model)
`ProjectFormat` (portable, MPL-2.0): a `CaptureRecord` holds the description, photos, the Object Capture images folder, and `PartDimension`s. Each dimension keeps every `DimensionReading` (value in mm, `source`: typed, LiDAR, scan or AI-inferred, ± tolerance, time, and an `ai` flag). The one used (`best`):
1. the person's own measurement, their latest if there are several (a second value is a correction);
2. otherwise the sensor reading with the smallest tolerance;
3. otherwise an inferred or AI-touched value.

Shown as the value plus a badge: "measured" (green), "LiDAR ±8 mm" (blue), "AI-inferred" (purple, once AI exists); weaker readings stay listed underneath ("Also 27.0 mm, LiDAR ±9 mm"). Schema and example: [`spec/capture.schema.json`](../spec/capture.schema.json).

## Saving (D-12)
Save makes a **new project** in the projects folder (the chosen folder, else *On My iPhone › Thingforge*), named from the description:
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
Apple's `ObjectCaptureView` does the guidance; Forge adds Continue → Start capture → (pass complete) Flip it · Another pass · Finish, and Cancel. Over-capture is on; images and checkpoint go into the capture's folder (Object Capture keeps the LiDAR depth and gravity in each image's metadata, which is where the model's real-world scale comes from). The live camera stops while it runs; until Object Capture's own camera is tracking, the flow says "Starting the camera…" instead of a black view with Continue. Make a model opens only after the walk-around has finished dismissing. Devices without Object Capture take photos by hand with the coverage hints (20 or more, two heights).

## Make a model: scan to printable, no AI
_Built for [forge-ios#40](https://github.com/h3ckman/forge-ios/issues/40), 2026-12-11. Plan: forge `docs/scanning.md` ("The best of both pipeline", steps 1–5)._

**Photos from anywhere:** besides the guided walk-around and the shutter, the Scan card's **Add photos** takes images from Photos (`PhotosPicker`, in their own format) or Files. Each is readied as it arrives (`CaptureKit.PhotoPreparation`): HEIC and JPEG within this device's `PhotogrammetrySession.limits.maximumInputImageDimension` keep their bytes under the extension their contents have (the picker's suggested extension can be wrong, and the session reads a folder by extension); anything else (PNG, ProRAW DNG, oversized) is re-encoded as HEIC at that size with its camera metadata. While picked photos arrive the card reads "7 photos · adding 22 more…" and Make a model waits. All of them go into the capture's `photos/`; with a walk-around as well, the capture is *mixed* and both sets are built together (hard links in a temporary input folder, so nothing is copied). The card counts photos against Apple's guidance (20 to 200 close-up photos with about 70 % overlap: 20+ to try, 50+ for a good model, 80+ for detail; `PhotoRecommendation`).

**Coverage, as suggestions:** before building, *Check coverage* runs a quick `PhotogrammetrySession` poses pass, places each camera, and shows a ring of eight sides named from the first photo (front, front left, left, …) plus the top, each filled by how well it's covered (three photos per 45° side, four from above; `PhotoCoverage`). The thinnest sides become prompts ("Take 3 more from the back"); tapping one returns to the camera with the prompt on the Scan card, counting down as photos come. Photos that didn't match the others are reported. Nothing blocks building.

**Make a model** opens when an Object Capture walk-around finishes, and from the Scan card once there's a walk-around or 20 photos.
1. **Build** (`CaptureKit.Reconstruction`): `PhotogrammetrySession` on the device at `.reduced`, the only level the iOS SDK offers, reusing Object Capture's checkpoint; progress with its stage and time left, Stop, and a `BGContinuedProcessingTask` (`SliceActivity(kind: .scan)`, `<bundle id>.scan.*`) so it keeps going in the background. Writes `model.usdz` into the capture folder and records it in `capture.json` (`model`). Where the device can't reconstruct, or for more detail, **Ask my Mac** writes `request.json` ([`spec/reconstruction-request.schema.json`](../spec/reconstruction-request.schema.json)) for the Mac helper (forge D-19) to build `model_raw.usdz` at `.raw`; the helper isn't built yet.
2. **Read** (`CaptureKit.ScanReading`): geometry through ModelIO with every node's transform; `metersPerUnit` and `upAxis` from the USD stage through iOS 27's USDKit, so units are read, not assumed. Where USDKit isn't there (macOS 26 test hosts) it takes Object Capture's meters, Y up, and the form says so.
3. **Make it printable** (`MeshKit`, portable, MPL-2.0, tested on Linux), `PrintableScan`:
   - **Units and axes:** ×1000 to mm; Y up becomes Z up with a quarter turn about X that keeps handedness (+Y → +Z, +Z → −Y), so faces stay outward.
   - **Repair:** weld the texture seams (0.001 mm), drop degenerate and repeated faces and any third face on an edge, drop floating specks under 1 % of the largest piece, orient faces consistently and outward, fill every hole (ear clipping in the hole's own plane, a fan from its center when that isn't simple). The result is checked for watertightness (every edge on exactly two faces running opposite ways).
   - **Decimate** over 200,000 triangles (quadric error collapses that refuse to pinch the surface or flip a face, so watertight stays watertight).
   - **Flat base:** a horizontal cut at the lowest flat region (the patch of tabletop or ragged rim at a scan's foot), adjustable with a slider against a side view; the cut is capped flat, rings and holes included.
   - **Size:** uniform scale so the width, depth or height matches a capture dimension's best reading (D-45 fused dimensions) or a typed value.
4. **Use this model:** writes `vN/<name>.stl`, `vN/<name>.3mf` (millimeters, provenance in its metadata) and `vN/<name>.recipe.json`, saves the capture as a new project in one write (D-12), and opens the Workspace with the model on the plate, slicing into `vN/`.

**When it can't build** ([forge-ios#59](https://github.com/h3ckman/forge-ios/issues/59)): `PhotogrammetrySession` fails with its public `RealityFoundation.PhotogrammetrySession.Error` or, during processing, the framework's internal `CoreOC.PhotogrammetrySession.Error`, seen only as a bridged domain and case index. Read from the iOS 27 CoreOC binary, its cases are `reconstructionError`, `snapshotURLError`, `imageURLError`, `initError`, `requestError`, `sampleError`, `processError` (6) and `storageFull`. `ReconstructionFailure` classifies both; Make a model says what happened and what to do in plain words (for error 6 on photos: they couldn't be matched to each other), offers **Walk around instead** (a guided capture built from its images alone) and **Ask my Mac instead**, and logs the raw error and each unusable image's reason (`app.forge.CaptureKit`, *Reconstruction*). Apple's documentation says iOS reconstructs from ordinary photos as well as Object Capture's, so imported photos aren't refused up front; the start panel says they must all be of one object, taken all round it, and how many this device uses.

**Recorded and replayable:** the recipe ([`spec/mesh-recipe.schema.json`](../spec/mesh-recipe.schema.json)) lists the source model and every step as data (`convertUnits`, `repair`, `decimate`, `planeCut`, `scale`, `centerOnBed`); `MeshRecipe.apply` rebuilds the same mesh from the same source, deterministically, so the Mac's `.raw` model can go through the same steps. forge D-51's shared shape-operation format (with a mesh-reference leaf) hasn't landed; when it does, `planeCut` and `scale` map onto its cut and scale operations and the recipe becomes a document in it (follow-up on #40).

**Needs a device check:** Object Capture → reconstruction end to end, building from library photos after #59 (whether error 6 was the photos or their format), the poses pass on imported photos (whether library photos carry gravity, so "above" is right), background continuation, ModelIO's reading of Object Capture's USDZ (units and transforms), the base suggestion and scale on real scans (forge spike S2), and time and memory at `.reduced`.

## Not yet
- AI: building the part from the suggested template (DesignKit, D-09), the AI chat in Describe, cloud generation and gap-filling as an opt-in subscription (D-38); plain-language controls such as accuracy ↔ speed.
- The Mac helper itself (D-19), scale transfer (ICP), and `scan` readings taken off the reconstructed model; reopening a saved capture's model to change its cut or size.
- Saving into an existing project (as a new capture there), and restoring an unsaved capture after the app is closed (staging is in the temporary folder).
- Turntable mode, scale-reference detection, snapping measuring points to edges.
- Checks on a real device: LiDAR measuring accuracy, photo orientation in every interface orientation, Object Capture end to end.
