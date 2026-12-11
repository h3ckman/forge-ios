# First test on a device (2026-12-11)

**Frozen report.** Alex ran `main` (1417d5f) on an iPhone 18 Pro, signed with a free personal team, and recorded two screen captures (8:46 and 2:43). This report collects his notes and a frame-by-frame review of both recordings, sampled every 2 s. Timestamps are `A m:ss` for the first recording and `B m:ss` for the second.

## Alex's notes
- The 3D model view (the plate) is very laggy; the G-code view is smooth.
- Some screens don't load or act oddly, especially Help.
- The first-launch guide never asked for local-network permission, so the printer couldn't be found until he went to Settings.
- Padding, spacing, wrapping and squished text in components. Extend Apple's components (buttons and so on) as far as possible.
- The iPhone UI is mostly good; a few buried controls and overloaded views.
- Making a model from existing photos failed with an error.

## Findings by area

### 1. Plate: 3D performance and behaviour
- **Lag while orbiting** (Alex; B 0:30, 0:44 show smeared frames). In the code, every camera step changes `PlateEditor.revision`. That re-runs `PlateCanvas`'s body and RealityKit's `update`, and `CanvasScene.sync` then redoes every object's fit check (`plate.fit(of:)`) and the gizmo, footprint and face passes on each frame. Meshes are built flat-shaded, which triples their vertices. The G-code view draws with Metal directly. To confirm with Instruments.
- The plate opens empty, with no model and no Slice panel; both appear about 2 s later and nothing says it's loading (B 0:22–0:24).
- The model shows red, "outside the build volume", while it looks mostly over the bed (B 0:38–0:42). The fit check may be wrong; to check.
- Tip cards cover the 3D view and the slice result for a long time ("Move around the plate", "Your first slice"; B 0:24, 1:02–1:22).
- The segmented control in the toolbar is truncated to "Pre… Pre…" (B, every plate frame).

### 2. Making a model from photos
- **Build fails:** "Placing the cameras…" for about 10 s, then "The operation couldn't be completed. (CoreOC.PhotogrammetrySession.Error error 6.)". The same error comes from "Build on this device" after "Lining the photos up" (A 3:14–3:46). The input was 29 photos picked from Photos. The error's word breaks mid-word ("Er-ror").
- Closing "Make a model" leaves the sheet half drawn over the camera, with a stray warning icon (A 3:48).
- Walk around (Object Capture) shows a black screen with only X and Continue for about 8 s (A 4:10–4:16).
- The photo count reads "7 photos" just after 29 were picked, then corrects itself (A 2:58).

### 3. First launch, printers and permissions
- **The welcome's "Find my printer" fails** with "That didn't work. Try again, or see how to do it yourself." and no system prompt (A 0:20–0:26). The local-network prompt first appears from Settings › Printers › Add a printer (A 0:56), so the welcome's search doesn't trigger it.
- Found printers show the raw interface suffix, for example `…%en0`, in the subtitle and the address (A 1:02, A 7:44).
- The New printer form squeezes the build volume fields together, cuts off the model placeholder ("Ender-3, MK4…"), and the Connection row scrolls under the title (A 1:02–1:06).
- "Enter it yourself" lists only Klipper (Moonraker) and OctoPrint, while the footer also names PrusaLink (A 7:44–7:50).
- The "Printer tab shows" picker goes blank (A 0:54), and its row wording is unclear (A 7:42).
- Notifications shows every toggle on before permission is granted (A 1:12–1:14).
- The Printer tab with no printer stacks three cards that say nearly the same thing ("No printer? Export works", "Export only", "Send G-code"), using custom pill buttons (A 7:32–7:36).

### 4. Help and content
- **Help pages open blank** with a yellow warning triangle ("AI in Forge", A 1:28–1:30; the other rows likely too).
- Discover's empty state says "Coming in Phase 1.", which is internal wording (A 0:38–0:48).
- Licenses › Qwen shows raw monospace text with hard line breaks, and the title is truncated (A 1:44).
- Search shows "No Results / Check the spelling…" before anything is typed (A 7:54).
- On Search, the tab bar highlights Printer (A 8:04, likely).

### 5. Projects
- **The iCloud projects folder never loads:** after choosing iCloud › Interests › 3D Printing, "Reading 3D Printing…" spins for over 2 minutes, and "Read Again" doesn't help (A 5:30–7:32). The folder holds about 9 subfolders and 1 STL. This is Alex's real projects folder.
- "Choose Folder…" opens the system picker on Recents, where Open is greyed out; you have to go to Browse. The picker opens twice (A 4:46–5:28).
- The empty state has two competing actions: a full-width "Learn more" and a small "Choose Folder…" (A 4:40).
- "Use This Device's Folder" wraps onto two lines (A 7:22).
- Long model names wrap across up to 6 lines (B 0:10–0:14).
- Files downloading from iCloud are greyed out with a spinner and no words (B 0:16–0:20).

### 6. Create (camera) screen
- **Overloaded:** over the camera sit the top bar, chips, a tip card, the "Photos from every side" card, the mode strip, the tool row and the tab bar. Most of the image is covered (A 1:54–4:38, A 8:06–8:18).
- The mode strip (MEASURE · SCAN · DESCRIBE · HYBRID · CUSTOM) is a custom control with tiny, low-contrast text.
- Truncated chips: "A box w", "Overall heig", "40 cm a…", "1 p…", "Photos from 5 m…", "AI Offp" (A 2:04–4:24, 8:20, 8:42; B 0:00).
- Translucent sheets and menus show the camera and cards through them, so text is hard to read ("Name this measurement", "Description", the AI menu; A 4:02, 4:34, 8:12).
- Cards overlap when switching modes (A 8:20), and the title "Create" overlaps the chips (B 0:00).
- The measurement reads 23.7 mm with "LiDAR ±10 mm" (A 4:02), an error almost half the value.

### 7. Slicing sheet and export
- **Overloaded:** printer, slicer, machine, process, filament, layer height, infill, supports, build volume, objects, position, rotation, size and the actions all sit in one long scroll (B 0:46–1:00).
- The process name is truncated in the middle; Layer height, Infill and Supports all just say "Process" (B 0:46–0:58).
- Rotation shows "-0 °"; an empty row sits between Duplicate and Delete; the object name overlaps its row (B 0:52–0:56).
- The Preview button disappears after the slice finishes (B 1:02 → 1:06).
- Sheet transitions glitch: a Done/Export bar sits over the result, and the whole screen pulls down to black (B 1:20–1:24).
- The Line Type menu cuts off "Brim" at the bottom (B 1:40).

### 8. AR (View in AR)
- It opens black for about 2 s (B 1:48), then never places the model in about 25 s aimed at a table and the floor (B 1:50–2:14).
- After closing, the camera image and the AR card stay visible under the G-code preview (B 2:16).
- The name in the AR card runs under the close button.

### 9. Welcome and general components
- Welcome: "Next" and "Learn more" are small custom capsules rather than standard buttons; one card wraps early; the footnotes are tiny (A 0:04–0:34).
- Settings: the "Printer" section header ghosts under the collapsed navigation bar (A 1:20, 1:32).

## What worked
Welcome splash and summary; the camera, local-network and Photos permission prompts and the photo picker; the Settings list; reopening the welcome; slicing progress and cancel; "G-code check: no problems found"; the export sheet (share, save to Files or SD card); **the G-code preview** (layer slider, readouts, smooth zoom and orbit); the Projects list; discovery once permission was granted; the tab bar.
