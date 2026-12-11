# Forge for iPhone and iPad

The iOS and iPadOS app of [Forge](https://github.com/h3ckman/forge): find a model, or scan or describe one; slice it on the device; print it on your Klipper printer at home or away; and keep a record of every version.

> **Status (2026-12-10): early.** The Printer tab (status and controls, tried on the real printer) and the Projects tab (your own model folders) work, and so does the Workspace's Prepare mode: import STL, 3MF, or OBJ, arrange the plate in 3D, and slice through a stand-in ([`docs/workspace.md`](docs/workspace.md)). Real slicing on the device comes next, through SlicerKit. Working name. Built first for one Creality Ender 3 Pro running Klipper. The whole project in one page: [Forge in one page](https://github.com/h3ckman/forge/blob/main/docs/summary.md).

## Tabs

**Discover · Create · Projects · Printer**, plus Search. Settings opens from a toolbar button. A tab bar on iPhone, a sidebar on iPad. Details: [`docs/app-structure.md`](docs/app-structure.md).

| Tab | For |
|---|---|
| Discover | Finding something to print: Featured, Forge Originals, Saved, import from a link |
| Create | Making something: import, scan, describe a part |
| Projects | Your projects folder in iCloud Drive: iterations, slices, print records |
| Printer | Live status, webcam, controls, tunes, files |

**Use as much or as little as you want.** Each tab works on its own: only browse models, only scan, only slice, only control the printer, or any mix. No printer is needed to start: any printer can take G-code exported to Files or an SD card, and printers on the network connect through Moonraker (any Klipper printer, however it was set up) or OctoPrint.

## How the repos fit

| Repo | Holds |
|---|---|
| [forge](https://github.com/h3ckman/forge) | The plan for every repo (`docs/`), the Raspberry Pi setup, the optional hub (later) |
| **forge-ios** (this repo) | The iPhone and iPad app, its extensions, and all its Swift packages (portable ones included), file-format schemas, and design tokens |
| [SlicerKit](https://github.com/h3ckman/SlicerKit) | On-device slicing: an engine-neutral Swift API with OrcaSlicer (and later PrusaSlicer) engines |

This app depends on tagged releases of SlicerKit through Swift Package Manager; for work on both at once, clone them side by side and open `Forge-dev.xcworkspace`. Packages another app needs later (Android) move out then; `PrinterKit` becomes its own library once its API settles (decision D-35 in `forge/docs/decisions/`).

## Requirements (planned)
- Xcode 27, iOS 27; iPhone and iPad designed together
- Full features on A17 Pro / M1 and later
- For printer control: a printer running Klipper and Moonraker (`forge/infra/pi` sets one up on a Raspberry Pi) or OctoPrint; any other printer takes exported G-code

## License
[AGPL-3.0](LICENSE): the app links slicing engines built on libslic3r. The packages that may be used outside the app (`ForgeCore`, `PrinterKit`, `ProjectFormat`, `ForgeTokens`, `CaptureKit`) are MPL-2.0, each with its own `LICENSE` ([`Packages/README.md`](Packages/README.md)). The Forge name and logo aren't licensed. Details: D-23 in `forge/docs/decisions/`.
