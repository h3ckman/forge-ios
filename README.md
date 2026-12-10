# Forge for iPhone and iPad

The iOS and iPadOS app of [Forge](https://github.com/h3ckman/forge): find a model, or scan or describe one; slice it on the device; print it on your Klipper printer at home or away; and keep a record of every version.

> **Status: planning, no code yet.** Working name. Built first for one Creality Ender 3 Pro running Klipper.

## Tabs

**Discover · Create · Projects · Printer**, plus Search. Settings opens from a toolbar button. A tab bar on iPhone, a sidebar on iPad. Details: [`docs/app-structure.md`](docs/app-structure.md).

| Tab | For |
|---|---|
| Discover | Finding something to print: Featured, Forge Originals, Saved, import from a link |
| Create | Making something: import, scan, describe a part |
| Projects | Your projects folder in iCloud Drive: iterations, slices, print records |
| Printer | Live status, webcam, controls, tunes, files |

**Use as much or as little as you want.** Each tab works on its own: only browse models, only scan, only slice, only control the printer, or any mix. No printer is needed to start, and any Klipper + Moonraker printer works, however it was set up.

## How the repos fit

| Repo | Holds |
|---|---|
| [forge](https://github.com/h3ckman/forge) | The plan (`docs/`), file formats (`spec/`), design tokens and icons, the portable Swift packages (`ForgeCore`, `PrinterKit`, `ProjectFormat`, `ForgeTokens`), the Raspberry Pi setup, the optional hub |
| **forge-ios** (this repo) | The iPhone and iPad app, its extensions, and its Apple-only packages |
| [SlicerKit](https://github.com/h3ckman/SlicerKit) | On-device slicing: an engine-neutral Swift API with OrcaSlicer (and later PrusaSlicer) engines |

This app depends on tagged releases of `forge` and SlicerKit through Swift Package Manager. For work across repos, clone all three side by side in one folder and open `Forge-dev.xcworkspace`. Android and other apps later get their own repos and share `forge` the same way (decision D-35 in `forge/docs/decisions/README.md`).

## Requirements (planned)
- Xcode 27, iOS 27; iPhone and iPad designed together
- Full features on A17 Pro / M1 and later
- A printer running Klipper and Moonraker (`forge/infra/pi` sets one up on a Raspberry Pi)

## License
AGPL-3.0 (the app links slicing engines built on libslic3r). The license file comes with the first code.
