# Store screenshots

_Status: the flow and script are in, with the rebuilt screens' walk behind `SCREENSHOT_REBUILT=1` (2026-12-20, [h3ckman/forge-ios#375](https://github.com/h3ckman/forge-ios/issues/375)); screenshots regenerated every release ([h3ckman/forge-ios#93](https://github.com/h3ckman/forge-ios/issues/93))._

Made by a UI test, never by hand, so every release can retake them in a few minutes and they always show the current app.

## Make them

In a normal terminal (the simulator can't start inside Claude's sandbox):

```bash
tools/store/screenshots.sh
```

The rebuilt screens (`overhaul.rebuilt`), until they're switched on for everyone:

```bash
SCREENSHOT_REBUILT=1 tools/store/screenshots.sh
```

It creates its own iPhone 18 Pro Max (6.9″, 1320 × 2868) and iPad Pro 13-inch (M5) (13″, landscape 2752 × 2064) simulators, sets Apple's usual status bar (9:41, full battery, Wi-Fi and signal), runs the `Screenshots` scheme's `StoreScreenshots` test (`App/UITests/StoreScreenshots.swift`, in its own test plan, `StoreScreenshots.xctestplan`, never in `Unit` or `Forge`: it slices on the simulator) once in light and once in dark, and copies the attachments here as `iphone/` and `ipad/`, replacing the last set. The iPad is in landscape (2752 × 2064); the test redraws each capture upright, since a landscape screenshot comes as portrait pixels with a rotation flag. Then delete the simulators. One device: `tools/store/screenshots.sh iphone`.

The app runs in demo mode from the launch argument (`-demo.enabled YES`): the sample projects and the simulated printer, fresh samples each run, no welcome, no tips and no Demo label. `SCREENSHOT_REBUILT=1` adds `-overhaul.rebuilt YES` and walks the rebuilt screens: Library, the sample project's page, its Print… onto the plate, Slice, the slice's Print…, then the Printer tab, Create's home and Discover. A first launch that shows no samples is launched once more ([#166](https://github.com/h3ckman/forge-ios/issues/166)). The slice in `02-sliced` is a real slice by the on-device engine.

## The set, in store order

| File | Shows |
|---|---|
| `01-plate-<device>-<appearance>.png` | The sample vase on the 3D plate in the Workspace |
| `02-sliced-<device>-<appearance>.png` | The same, sliced on the device: time, filament, layers, Print… |
| `03-preview-<device>-<appearance>.png` | The toolpath preview of that slice |
| `03-print-<device>-<appearance>.png` | Rebuilt screens only, in place of `03-preview`: the slice's Print… hand-off |
| `04-project-<device>-<appearance>.png` | The sample project with its saved slice and thumbnail |
| `05-printer-<device>-<appearance>.png` | The simulated printer printing the vase: progress, time left, temperatures, controls |
| `06-create-<device>-<appearance>.png` | Create. The simulator has no camera, so this shows Create's no-camera screen; retake it on a device for the store if it reads as empty |
| `07-discover-<device>-<appearance>.png` | Discover, which in this release says what's coming. Leave it out of the store set until Discover lists models |

App Store Connect takes up to 10 per device size; upload the light set (Alex chooses; dark can go in a later version). Framed marketing images with captions are a later choice (forge plan step 6); these are plain screenshots, which Apple accepts as they are.

The screenshots are ignored by git (`.gitignore`) until Alex has looked at them: they're 2–4 MB each and change every release. After his approval, attach the chosen set to the GitHub release, or commit it (decide then).
