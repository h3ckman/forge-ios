# The UI overhaul's app-wide pass: the shell, the extensions, demo mode and the generators in pictures

_2026-12-20 ([h3ckman/forge-ios#375](https://github.com/h3ckman/forge-ios/issues/375), part of [h3ckman/forge#212](https://github.com/h3ckman/forge/issues/212)). Frozen report: not updated after it merges. What each screen is built from is in the kept-current [`docs/ui/screens.md`](../ui/screens.md)._

## What was taken
- **Snapshot references** committed beside their suites, skipped in the `Unit` plan like every snapshot suite: `OverhaulShellSnapshotTests` (the Demo accessory: compact, dark, AX3) and new cases in `OverhaulCreateSnapshotTests` (the Generators shelf, the Name Keychain and Name Plate editors, the plate's hand-off). iPhone 18 Pro Max simulator, iOS 27.2.
- **Pictures from throwaway tests** (rendered from the real sources, never committed): the share extension and Quick Look's preview.
- **The store screenshot test's run** with the switch off and on (`StoreScreenshots.xctestplan`, `SCREENSHOT_REBUILT=1`), and a live run of each generator from the shelf to the plate. These stay local, in `thingforge-captures/overhaul-app-wide/` beside the repos.
- **Branch:** `feat/overhaul-app-wide`.

## The shell and demo mode
![The Demo accessory over Discover: Light, Dark, AX3](2026-12-20-overhaul-app-wide/shell-demo.jpg)

| Picture | Screen |
|---|---|
| `shell-demo-accessory` compact, dark, AX3 | [The shell](../ui/screens.md#the-shell), [Demo mode](../ui/screens.md#demo-mode) |

At AX3 the text behind the accessory shows through its glass, as it does through the tab bar: a snapshot draws glass without its blur. It's on the device pass.

## The share extension and Quick Look
![Save to Thingforge: ready in Light, Dark and AX3, saved; Quick Look for large G-code and a model](2026-12-20-overhaul-app-wide/extensions.jpg)

| Picture | Screen |
|---|---|
| `share-ready` Light, Dark, AX3; `share-saved` | [Share extension](../ui/screens.md#share-extension) |
| `quicklook-large-gcode`, `quicklook-model` | [Quick Look preview](../ui/screens.md#quick-look-preview) |

## The generators
![Create's home with the Generators shelf in Light and Dark; the Name Keychain editor and at AX3; the Name Plate with no text; a keychain on the plate](2026-12-20-overhaul-app-wide/generators.jpg)

| Picture | Screen |
|---|---|
| `home-generators` compact, dark | [Create home](../ui/screens.md#create-home) |
| `generator-keychain` compact, AX3; `generator-plate-invalid` | [Generators](../ui/screens.md#generators) |
| `plate-text-keychain` (live) | [The plate](../ui/screens.md#the-plate) |

## The store screenshots, rebuilt
![The sample project, its plate, sliced, the print hand-off, the Printer tab, Create, Discover](2026-12-20-overhaul-app-wide/store-rebuilt.jpg)

The test's walk with `-overhaul.rebuilt YES`. Its hand-off (`03-print`) was taken before the fix below.

## The plate's hand-off, fixed
![The hand-off: Print alone under the printer, Upload Only as its own card; and at AX3](2026-12-20-overhaul-app-wide/hand-off.jpg)

Phase 2's hand-off drew the filled Print as the first row of the Upload Only card, cutting its top corners. Print now stands alone under the printer's name.

## What the pictures showed
Fixed in this pass:
1. **The hand-off's Print fused onto Upload Only** (above).
2. **The print sheet's preview reached the real printer** at `forge-pi.local`: it uses demo mode's simulated printer now, as its snapshot test does.
3. **The notifications snapshot waited on iOS** and once failed on CI: iOS's permission is behind a seam, and the test hands it a fixed answer.

Not fixed:
4. **The generator editor's number rows** stack their field under long names ("Plate Thickness", "Hole Diameter") while short ones keep it beside: the kit's `NumberEntry` sizes its field by its title. The kit is frozen; it goes on the kit's next release.
5. **The Rebuilt Screens switch from a launch argument lasts only for the process it starts.** A copy of the app already running, or started by a link, runs today's screens. Not a bug in the app (`docs/app/navigation.md` says so); Settings › Developer keeps the switch on.

## Known gaps
- **Two copies of the 3D renderer link** (Sampo3D 0.3.0's and the ViewportKit 0.2.0 one SlicerKit 0.2.0 ships): 579 shared global symbols, one definition kept, harmless while the pins stay frozen. The app's project declares ViewportKit with no products so SlicerKit resolves. Both go with h3ckman/forge#280 (SlicerKit onto Sampo3D, then forge-ios's pin move, which also measures the app's size).
- **The extensions' new look is unconditional:** they can't read the Rebuilt Screens switch.
- **Not in this pass:** RealityKit's removal (#219, #220), which changes the switch-off plate; it goes with switch-on.

## The device pass
Everything only a device can show, from every "Not yet" in `screens.md` for Phases 1 and 2 and this pass. Alex at his iPhone and iPad with this branch, Rebuilt Screens on in Settings › Developer:
- **The camera (C2):** the live feed and its fade-in; LiDAR measuring and the depth overlay with Use; Scan's lenses, Macro and auto-macro; tap to focus and hold to lock; Camera Control's click and slides inside the cover; Object Capture and its X; photo flash and haptic; the cover's zoom from each hero button; the Action button running Open the Camera; Instruments (the frame rate, open to first frame).
- **The scan (C2):** Object Capture and building on the device.
- **The plate (C3):** Instruments at 120 Hz; the phone on its side; the iPad's arrangements by hand (on the 13-inch iPad in portrait the object list floats over the canvas's leading controls); the inspector column that looked dimmed on the expanded window.
- **The generators (G3):** Name Keychain and Name Plate made on the device and sliced; the plate drawn by Sampo3D's renderer; app launch and size unchanged to the eye (the measured size comes with forge#280).
- **Printing:** a print to the real printer from the hand-off and from Library's print sheet, through the preflight (Alex's call each time, D-17).
- **The shell:** the tab kept after a relaunch; `forge://` links from Notes or Safari (a project, a printer, a Settings page, a model); the Demo accessory's glass over scrolling content, and Exit.
- **System surfaces:** the Lock Screen Live Activity and the Dynamic Island; Siri's printer snippets; Save to Thingforge from Files and Safari; Quick Look in Files; Spotlight finding a project with its thumbnail and opening it; Spotlight empty of demo samples while demo mode is on.
- **Layouts:** landscape on the phone; the iPad layouts (sidebar, columns); Light, Dark, AX5 and right to left on a few screens.
