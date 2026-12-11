# Create: camera first, every source fused

_Status: first version built (forge D-45, [forge-ios#17](https://github.com/h3ckman/forge-ios/issues/17)), 2026-12-10. Shared plan in `forge`: `docs/decisions/D-45-create-camera-first-fused-capture.md`, `docs/scanning.md`, `docs/design-pipeline.md`. UX review: forge `docs/research/ux-landscape.md`, "Create: camera first"._

The Create tab opens to a live camera with overlays. A part can start from words, a few numbers, photos, a LiDAR measurement, an Object Capture walk-around, or a file, in any combination, and every dimension shows where its number came from.

## Modes and AI (D-45 update, 2026-12-11)
A **mode carousel** sits above the capture bar, like the Camera app's (tap a mode, swipe across the camera, or with VoiceOver swipe up and down on "Mode"). Each mode changes the card above the carousel and the capture bar; underneath, it mostly changes what the assistant will be told and asks.

| Mode | Card | Capture bar | AI default | Works without AI |
|---|---|---|---|---|
| **Measure** | "Next: …" with the template's dimensions as a checklist | Import · Type · **+** (adds a LiDAR point; types without LiDAR) · Photo | Off | Yes |
| **Scan** | Tips for a good scan | Import · Measure · shutter · Walk around (Object Capture) | Off | Yes |
| **Describe** | The describe field; it pulls up into a chat sheet | Import · Type · shutter · Questions | Lead | Yes: fixed guided questions (what it is, then the dimensions that matter, one at a time; numbers land as typed readings) |
| **Hybrid** (default) | Describe field, prompts, a note that AI fills gaps once available | Import · Measure · shutter · Walk around · Type | Help | Yes: every tool, without filling |
| **Custom** | Fields for each dimension | Import · Type · shutter · All | Off | Yes (templates come with on-device design, D-09) |

**AI control** (top left): *Off · Help · Lead* per mode, the person's choice kept per mode, capped by the **tier**: no AI → Off; on-device AI (Apple's model) → up to Help; cloud AI (opt-in, later a subscription) → Lead. Steps above the tier show disabled with what they need. The tier comes from Settings › AI (`AIServices.tier`, [`ai.md`](ai.md)): Apple's on-device model when Apple Intelligence is on, Lead with the person's own Claude key, Off when neither is ready. The cap per tier (Help on device, Lead in the cloud) is a first proposal: easy to change once the on-device model is tried.

**Help in Hybrid:** *Suggest a template* asks the chosen model for a template and its values (`create.fill-template`, [`ai.md`](ai.md)); the person keeps what they want, and the lengths AI chose enter the capture as AI-inferred readings naming the model.

**AI is always labelled:** a reading AI produced or changed carries `ai: true` in `capture.json` and an **AI** mark beside its source badge ("6.0 mm, AI-inferred"; "41.0 mm, LiDAR ±2 mm, AI-corrected"). AI-touched readings rank below anything measured by the person or a sensor. The capture also records its mode and AI level.

## The screen

```
iPhone (compact)                          iPad (expanded and wider)
┌──────────────────────────────┐          ┌───────────────────────────────┬──────────────┐
│ Create            ☰  Save  ⚙︎ │          │ Create                        │ Capture      │
│ [More light] [3 photos] [32 cm]         │ [3 photos] [32 cm] [4 of 12]  │ Description  │
│                              │          │                               │ Dimensions   │
│          live camera         │          │          live camera          │  Rail  25.2  │
│              ⊕               │          │              ⊕                │  ✓ measured  │
│                              │          │                               │  Width 42.1  │
│ ┌──────────────────────────┐ │          │   ┌───────────────────────┐   │  LiDAR ±8 mm │
│ │ Describe the part…       │ │          │   │ Describe the part…    │   │ Still wanted │
│ │ [Hole diameter?] [Width?]│ │          │   │ [Width?] [Height?]    │   │ Photos       │
│ └──────────────────────────┘ │          │   └───────────────────────┘   │ Save         │
│  Import Measure ◯ Walk  Type │          │   Import Measure ◯ Walk Type  │              │
└──────────────────────────────┘          └───────────────────────────────┴──────────────┘
```

- **Camera** (`CaptureKit.LiveCamera`): ARKit with scene depth on LiDAR devices; AVFoundation preview and full-resolution photos otherwise; a placeholder in the Simulator, without a camera, or with camera access off. Describing, typing measurements and importing work in every case (D-36).
- **Status along the top:** hints only when something needs fixing (more light, move closer or back, hold steady, photos from more sides), the photo count, the LiDAR distance to what's in the middle, and angles covered (twelve 30° sides around the object, from where each photo was taken).
- **Describe** (type, or dictate with the keyboard's microphone): starter chips while empty ("A hook for…", "A box with a lid for…"), then **prompts for the dimensions that matter**, picked from the description's words (hole diameter, size of what it holds, screw spacing, thickness it mounts on, inside width, then overall width, depth and height). The on-device model takes over this choice later (D-09).
- **Capture bar** (Hybrid; other modes above): Import (hold for "Start with a test cube"; both open the Workspace as before), Measure, the shutter, Walk around (Object Capture, where `ObjectCaptureSession.isSupported`), Type a number. In compact height (a phone in landscape) the carousel and an icon-only bar stand on the trailing edge and the card moves to the top, clear of the floating tab bar.
- **Details** (`CaptureDetails`): `.inspector`, a column on expanded and large windows (open by default there) and a sheet on narrow ones. Description, dimensions with their badges, "Still wanted" rows to type values straight in, photos, Save.

## Measuring
Like Apple's Measure: a reticle in the middle and the shutter turns into **+**; tapping the view also places a point. Two points make a length. Each point is the LiDAR depth under it unprojected with the camera's intrinsics (`Measuring.unproject`), so the number comes from depth, not from plane estimates. Without LiDAR, Measure opens the typed entry and says why: Forge doesn't offer a number it can't stand behind.

**Tolerance:** ±(5 mm + 1 % of the distance from the camera), doubled when either point's depth confidence isn't high, rounded up to whole millimeters. Deliberately wide (published tests of phone LiDAR find about a centimeter of error at arm's length); forge spike S2 replaces it with measured figures.

## Fused dimensions (the data model)
`ProjectFormat` (portable, MPL-2.0): a `CaptureRecord` holds the description, photos, the Object Capture images folder, and `PartDimension`s. Each dimension keeps every `DimensionReading` (value in mm, `source`: typed, LiDAR, scan or AI-inferred, ± tolerance, time, and an `ai` flag). The one used (`best`):
1. the person's own measurement, their latest if there are several (a second value is a correction);
2. otherwise the sensor reading with the smallest tolerance;
3. otherwise an inferred or AI-touched value.

Shown as the value plus a badge: "measured" (green), "LiDAR ±8 mm" (blue), "AI-inferred" (purple, once AI exists); weaker readings stay listed underneath ("Also 27.0 mm, LiDAR ±9 mm"). Schema and example: [`spec/capture.schema.json`](../spec/capture.schema.json).

## Saving (D-12)
Save makes a **new project** in the projects folder (the chosen folder, else *On My iPhone › Forge*), named from the description:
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
Apple's `ObjectCaptureView` does the guidance; Forge adds Continue → Start capture → (pass complete) Flip it · Another pass · Finish, and Cancel. Over-capture is on; images and checkpoint go into the capture's folder. The live camera stops while it runs. Reconstruction isn't wired yet: on device at `.reduced`, or the Mac helper at `.raw` (D-19, forge `scanning.md`).

## Not yet
- AI: building the part from the suggested template (DesignKit, D-09), the AI chat in Describe, cloud generation and gap-filling as an opt-in subscription (D-38); plain-language controls such as accuracy ↔ speed.
- Reconstruction, scale transfer, and `scan` readings taken off the reconstructed model.
- Saving into an existing project (as a new capture there), and restoring an unsaved capture after the app is closed (staging is in the temporary folder).
- Turntable mode, scale-reference detection, snapping measuring points to edges.
- Checks on a real device: LiDAR measuring accuracy, photo orientation in every interface orientation, Object Capture end to end.
