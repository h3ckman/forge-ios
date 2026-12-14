# The wgpu plate: device gate

_Status: gate waived, 2026-12-13. Alex made wgpu the plate's default on his own judgement of performance ([#218](https://github.com/h3ckman/forge-ios/issues/218), forge [D-56](https://github.com/h3ckman/forge/blob/main/docs/decisions/D-56-one-wgpu-viewport-renderer.md)); RealityKit is a developer fallback. This page stays as the checklist for comparing the two on a device. Plan: forge [`docs/plans/wgpu-viewport.md`](https://github.com/h3ckman/forge/blob/main/docs/plans/wgpu-viewport.md)._

The Prepare plate draws with ViewportKit's wgpu renderer (`ViewportKitRender`, [VK-13](https://github.com/h3ckman/ViewportKit/blob/main/docs/decisions.md)), or with RealityKit when the developer switch asks. Only the drawing changes: the camera, gestures, picking, the gizmo's hit areas, snapping, the controls, VoiceOver and the keyboard are the same code for both (`PlateEditor`, `CanvasInput`, `PlateCanvas`). This page is what to try on an iPhone and an iPad to compare them, and what "pass" meant before the gate was waived. The G-code preview passed its own gate the same way (SlicerKit SK-32).

## What's in the switch
- **Settings › Developer › Use RealityKit Plate:** off (wgpu) by default. It takes effect the next time a Workspace opens. The old Plate renderer picker's choice isn't carried over: every install draws with wgpu until the switch is turned on.
- **Show Frame Times** (with wgpu): a label over the plate with frames drawn in the last second, and the median and worst time of the draw call on the CPU.
- What wgpu draws, from `WGPUCanvasScene`: the bed (plate, 10 mm grid with 50 mm major lines, the build volume's edges, red when something is outside), the objects (flat shaded from their own triangles, the accent when selected, red when outside the volume, with diagonal stripes on the part that's outside), the gizmo (move arrows, turn rings, scale arms and knob, yellow while dragged), the footprint while dragging, and the lay-flat faces.
- Known differences, by design: handles draw in front of the object (RealityKit hides the part of a ring behind it); grid lines are one pixel wide rather than 0.25 mm bars; the lighting is ViewportKit's (a key light from behind the viewer, sky and ground ambient), not RealityKit's.

## Before you start
1. Build and run `Forge.xcodeproj` on the device in **Release** (Product › Scheme › Edit Scheme › Run › Build Configuration: Release), so frame times mean something. Signing as usual (`Config/Signing.local.xcconfig`).
2. Put test models in Files › On My iPhone (or iPad) › Thingforge, in one project folder:
   - a small one (a 20 k triangle part, such as a calibration cube or a Benchy);
   - a big one, around 1 M triangles (a high-resolution scan or sculpt);
   - if you have it, a very big one, 3–5 M triangles.
3. Turn on Settings › Developer › Show Frame Times (shown while Use RealityKit Plate is off).

## What to try (iPhone 18 Pro, then an M-series iPad)
Do each step with Use RealityKit Plate on first, then off (wgpu), on the same model, and note what differs.

1. **Open.** Open the big model from Projects. Note how long until the plate shows it, and that the first frame appears without touching anything.
2. **Orbit, pan, zoom.** One finger to orbit for ten seconds without stopping, two fingers to pan, pinch to zoom. With wgpu, the label should read close to **120 fps** while your finger moves, with a draw time of a couple of milliseconds. Does it feel as smooth as RealityKit, or smoother? Any stutter, tearing or flashing?
3. **Select and move.** Tap the model; drag it across the bed; drag an arrow. Drag it past the bed's edge: the volume turns red, the footprint turns red, the part outside is striped, and the Slice button warns. Drag it back.
4. **Rotate and scale.** Switch to Rotate (rings) and Scale (arms and the white knob); drag each handle. The handles sit where your finger grabs them, and stay the same size on screen while you zoom.
5. **Lay flat.** Choose Lay on face: the candidate faces show translucent white, the face under your finger in the accent, and a second tap lays it flat.
6. **Several objects.** Duplicate the small model three times and Arrange. Select each in turn.
7. **Pencil and trackpad (iPad).** Pencil drags with fine snapping while a finger orbits; trackpad right-drag pans and scroll zooms. Same as RealityKit?
8. **Resize (iPad).** Stage Manager: resize the window across compact, medium and expanded. The plate redraws at every size; selection and camera stay.
9. **Accessibility.** VoiceOver: the plate reads its objects and offers the same actions. Increase Contrast and Reduce Motion: nothing changes on the plate itself.
10. **Heat.** Orbit the big model continuously for two minutes. Does the frame rate hold, and does the phone get warmer than with RealityKit?
11. **Memory.** In Xcode's Debug navigator, note the memory with the big model open, for each renderer.
12. **Back and forth.** Close the Workspace, switch the renderer in Settings, reopen; do it a few times. No blank plate, no crash.

## Pass
wgpu replaces RealityKit on the plate when, on both devices:
- everything in steps 1–9 looks and behaves the same as with RealityKit, apart from the known differences above, or better;
- orbit with the 1 M triangle model holds about 120 fps on the iPhone 18 Pro and the iPad's top rate, with no visible hitches, and feels at least as smooth as RealityKit;
- the plate opens no slower than RealityKit and its first frame shows without a touch;
- memory with the big model is no higher than RealityKit's, and two minutes of orbit don't heat the device more;
- nothing crashes or goes blank.

If any of these fails now, the failure becomes an issue under forge#51, and Use RealityKit Plate is the way around it meanwhile.

## Report
Comment on [#94](https://github.com/h3ckman/forge-ios/issues/94) with, for each device and renderer: open time, the fps and draw times from the label while orbiting the big model, memory, and anything that looked or felt different (screenshots welcome). Once wgpu is the only plate renderer, `CanvasScene` and the switch go.

## Simulator numbers (iPhone 18 Pro simulator, Debug app, Release renderer, Apple M-series Mac)
These say the drawing is cheap; they can't say how a device feels (the simulator caps at 60 Hz and draws with the Mac's GPU).

| Model | Orbit with wgpu | Draw call on the CPU, median (worst) | Dragging across the volume's edge |
|---|---|---|---|
| Torus knot, 19 k triangles | 59–60 fps | 0.4 ms (0.6) | 0.4 ms (0.6) |
| Torus knot, 1 M triangles | 59 fps | 0.6 ms (0.8) | – |

- Opening: the first frames after the Workspace opens cost up to about 200 ms on the CPU, once per app launch: wgpu builds its pipelines on the first draw (D-56's spike measured about a second for the device and shaders on the first launch after install). Step 1 above is where a device shows whether that's noticeable.

- Same camera: the wgpu and RealityKit plates line up pixel for pixel; the differences are shading and grid lines (mean channel difference 3.2/255 over the canvas, 7 % of pixels more than 24 levels apart, all on surfaces and lines). `ModelViewerTests` checks the projection against `OrbitCamera`, the handles against `GizmoLayout`, and draws a selected cube offscreen.
- Found and fixed while measuring: the first frame was lost when the Workspace slid in (the surface now draws for half a second after it appears or resizes); turning the volume red rebuilt the bed's pipelines (a 15.6 ms frame); it now only replaces its vertices.
