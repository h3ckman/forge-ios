# Plan: Polish from device testing: buttons, the welcome, Library, and Create's first real part ([h3ckman/forge-ios#227](https://github.com/h3ckman/forge-ios/issues/227))

**Status:** done (2026-12-16) · **Updated:** 2026-12-16

**Outcome:** Landed in [#228](https://github.com/h3ckman/forge-ios/pull/228), which closed [#227](https://github.com/h3ckman/forge-ios/issues/227) on 2026-12-14.

**Goal:** fix what Alex found on his iPhone 18 Pro on 2026-12-14. Buttons follow one rule you can see. The welcome looks like Apple's. Library opens models the way Files does. Create finally gets from a few words or a measurement to a part on the plate, with feedback at every step.

## What Alex saw, as a user
**Buttons.** *"Are the buttons and text inside them standard sizing? The discover details screen looks a little different than the Slice button."*
- Discover's *Open in Workspace* and the plate's *Slice* already share a role and a size: `.actionButton(.primary)`, Apple's small control size, 28 pt.
- What looks off is the width. Stretched across the screen, a 28 pt button reads as a thin bar. Apple's own full-width buttons are large (50 pt): welcome sheets, pairing sheets, and Books' and Music's lead actions.
- The rest of the app's bordered buttons sit at their natural width. There, small is right, and it's what Alex chose on 2026-12-13 ([forge#121](https://github.com/h3ckman/forge/issues/121)).

**Welcome.** *"Can we make the screen look a little better?"*
- The symbols are orange (`Tokens.Color.accent`), while Continue and every other control are the system blue.
- The privacy line floats in the middle of the screen.
- Continue sits on a grey bar.
- The title is the same size as Apple's, but the icon and rows are spaced tighter than Apple's What's New sheets.

**Library.** *"Clicking on an stl or gcode should just open the 3D viewer directly. Categories are gone, I liked that too. What else is missing?"*
- Most projects hold one model or one G-code file: anything from Discover, an import, or a slice. Tapping one pushes a project page with an *Open* button, so opening a file takes two taps.
- Files already open in one tap.
- The kind picker (All · Models · Prints · Captures) became search scopes in #212, so it shows only while searching.
- A capture-only project, such as the *Tape measure*, has no model to draw, so its card shows a folder icon instead of a photo.

**Create.** *"I have yet to be able to generate an actual model using anything provided on this screen."*
- **Nothing makes a part.** *Make It* is enabled only for Scan, once there are 20 photos. For Part its note says it "comes with Thingforge's part templates", and none exist in the app. So the screen collects descriptions, photos and measurements and only ever saves them.
- **No feedback.** Taking a photo in Part only adds it to the capture, with no flash, no count and no sound. *Use* on the measured box adds three readings without saying so.
- **The same dimension twice.** When *Use* gives a dimension a reading too uncertain to use, the dimension shows (with its warning) *and* its prompt shows again as an empty row. `CaptureSession.prompts` still wants the dimension, and the typing page lists both. This is a bug.
- **Save beside Make It.** Two buttons of almost equal weight, and neither says what happens next. After Save, all you get is an alert.
- **Part · Scan.** The two words don't say what each one makes.
- **The overlay that helped.** The camera's hint line shows only for light, distance and steadiness. Nothing tells a first-time user what to do: point at the part, tap *Use*, take photos.
- **Two text fields.** "Describe the part" over the camera and "What do you want to make?" on the typing page are the same text with different prompts.
- **Measurement accuracy.** LiDAR's ±17 mm makes most small dimensions "too uncertain to use", and the box around the tape measure took in the cable beside it (269 mm wide). This needs device recordings (`ARFrameRecorder`) to tune, not guesses. It's step 9.

**Words.** *"The terms used between screens don't match. Some places we see "Workspace" some "Projects" and some "Models"."*
- The navigation rework (forge D-33 update, 2026-12-12) renamed the Projects tab to Library and the Workspace to the plate. Some screens never changed: Discover's *Open in Workspace*, *Add to Projects* and *Show in Projects*, a Shortcut's description, the plate's help page and two notes.
- The project badge on Library cards used the layers symbol that Search uses for *Prints*.

## Words people read
One meaning each, on every screen (written into forge `docs/ui-design.md`):

| Word | Means | Not |
|---|---|---|
| **Library** | The tab, and everything it holds: your folders, projects and files | Projects (as a place) |
| **Project** | A folder holding a model and what was made from it: slices, prints, captures | |
| **Model** | A 3D file you can print: STL, 3MF, OBJ | Part (except in Create's *Part* goal), object (except one item on the plate) |
| **Print** | A sliced file ready for the printer (G-code), and the act of printing it | Slice (as a noun) |
| **Capture** | What Create's camera kept: photos, measurements, a walk-around | Scan (as a noun for the files) |
| **The plate** | Where a model is arranged, sliced, previewed and sent: *Open on the Plate*, *New Plate* | Workspace |

## Decisions taken here (for Alex to confirm)
1. **Full-width buttons are large.** A bordered button that fills its column (Discover's actions on a phone, the plate's Slice and Print, Create's Make It, the welcome's Continue) is 50 pt. Every other bordered button stays at the one small size. It's one switch in `ActionButton` (`fillsWidth:`), recorded in forge `design/components/buttons.md`.
2. **One accent, the system blue,** on the welcome. The orange brand colour stays in the icon. Apple's welcome sheets tint their symbols with the app's tint, the same colour as Continue.
3. **A project with one file is that file.** Tapping it opens the file in 3D, the same as tapping a loose file. Projects with several files, or only captures, still open their page. Get Info and the context menu still reach the project.
4. **The kind picker is back** as a segmented control at the top of every folder, as before #212. It also stays as search scopes.
5. **Make It is the one way forward, and it saves.** It builds the part, saves the project (the capture and `model.stl`) and opens it on the plate. *Save* becomes *Save for Later* (text style) for a capture you want to keep without a model.
6. **First templates built on the device:** a spacer, a round holder, a box with a lid, and a block the size you measured (*Replacement part*). They're built from `CatalogKit`'s shape meshes (tube, prism), each a watertight shell. The other templates (hook, bracket, cable clip, knob) need holes and curves, so they wait for the generator core on Manifold (forge D-61). Until then the screen says which shapes it can make.
7. **Part · Scan keep their names,** with a line under the switcher that says what each makes ("Make a part that fits", "Copy an object in 3D"). Renaming them is Alex's call.
8. **One describe field.** Both pages use the same text and prompt: "What do you want to make?" for Part, "What are you scanning?" for Scan.

## Steps, in order
| # | Step | Issue | State |
|---|---|---|---|
| 1 | This plan | forge-ios#227 | done |
| 2 | Buttons: `fillsWidth` at the large size; Discover, Slice and Print, Make It and the welcome use it; forge `buttons.md` updated | forge-ios#227 | done |
| 3 | Welcome: one accent, Apple's spacing, privacy line above Continue, no grey bar | forge-ios#227 | done |
| 3a | Words: *Open on the Plate*, *Add to Library*, *Show in Library*; "Workspace" gone from what people read; one symbol per kind; the word list in forge `ui-design.md` | forge-ios#227 | done |
| 4 | Library: single-file projects open in 3D (*Show Project* in the context menu), the kind picker, capture photos as thumbnails | forge-ios#227 | done |
| 5 | Create: each dimension once, feedback on photos and *Use*, a coaching line over the camera, one describe prompt, a line under Part · Scan | forge-ios#227 | done |
| 6 | Create: *Make It* builds a spacer, holder, box with a lid or block, saves it and opens it on the plate | forge-ios#227 | done |
| 7 | Library, later: recents across folders, print history and status on cards, sort by last printed, iPad sidebar counts | follow-up | not started |
| 8 | Create, later: templates with holes and curves on the generator core (D-61); AI picks the template and fills it in (D-51, Apple's on-device model first) | follow-up | not started |
| 9 | Create, later: measurement accuracy. Record frames on the device of a tape measure and a small box, tune `ObjectBox.fit` against them, and revisit LiDAR's tolerance rule for objects under 10 cm | follow-up | not started |

## Still missing in Library, from a maker's point of view
- **Recents:** the files opened, sliced or printed last, across folders. *Continue* shows only the last plate.
- **Print history and status on the card:** "Printed 2× · last 3 days ago · 1 h 12 m", and a badge while a print from that project is running.
- **Sort by last printed.**
- **Share** a file from the context menu, to AirDrop or Messages. Left for later: a file in a folder the person chose needs its security scope held while the share sheet reads it, which wants a device check.
- **Empty states that offer the way in:** a new folder offers *Find a Model* and *Import a File*.
- **iPad sidebar:** counts beside the kinds, and the folder you're in highlighted.

## How we'll know it's done
- On a phone: Discover's *Open in Workspace*, the plate's *Slice* and Create's *Make It* are the same height. Buttons in rows and empty states are unchanged.
- The welcome has one accent colour.
- In Library, a project with one STL opens on the plate in one tap, a G-code project opens its toolpath, and the kind picker shows without searching.
- In Create, typing "a spacer" and three sizes, then *Make It*, puts a spacer on the plate and saves it in Library. *Use* says what it added. Every photo flashes and counts. No dimension shows twice.
- The full test plan passes locally, with snapshots recorded at the classes each screen branches at.
