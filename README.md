<p align="center"><img src="https://raw.githubusercontent.com/h3ckman/forge/main/design/brand/icon/export/github/icon-512.png" alt="Thingforge app icon: a steel anvil with a spark" width="128"></p>

# Thingforge for iPhone and iPad

**[Thingforge](https://thingforge.app)** ("Thingforge: Make It Real") is the iOS and iPadOS app: find a model, or scan or describe one; slice it on the device; print it on your printer at home or away; and keep a record of every version.

Built first for a Creality Ender 3 Pro running Klipper. The whole project in one page: [Thingforge in one page](https://github.com/h3ckman/forge/blob/main/docs/summary.md).

## Tabs

**Discover · Create · Library · Printer**, plus Search in its own circle. Settings opens from a toolbar button. A tab bar on iPhone; on iPad the tabs adapt to a sidebar. Details: [`docs/app/navigation.md`](docs/app/navigation.md).

| Tab | For |
|---|---|
| Discover | Finding something to print: Featured, Thingforge Originals, Saved, import from a link |
| Create | Making something: import, scan, describe a part |
| Library | Your models, prints and captures, in the folders you choose: iterations, slices, print records |
| Printer | Live status, webcam, controls, tunes, files: whatever your printer's connection allows |

**Use as much or as little as you want.** Each tab works on its own: only browse models, only scan, only slice, only control the printer, or any mix. No printer is needed to start. Printers connect through connectors (forge D-39): export to Files, an SD card or AirDrop for any printer; Moonraker for printers that ship with Klipper or any Klipper + Moonraker setup; OctoPrint; PrusaLink, Elegoo and Bambu (LAN Developer Mode) later. A Raspberry Pi with Klipper (`forge/infra/pi`) is an upgrade, not a requirement.

## How the repos fit

| Repo | Holds |
|---|---|
| [forge](https://github.com/h3ckman/forge) | The plan for every repo (`docs/`), the Raspberry Pi setup, the optional hub (later) |
| **forge-ios** (this repo) | The iPhone and iPad app, its extensions, and all its Swift packages (portable ones included), file-format schemas, and design tokens |
| [SlicerKit](https://github.com/h3ckman/SlicerKit) | On-device slicing: an engine-neutral Swift API with OrcaSlicer (and later PrusaSlicer) engines |

This app depends on published releases of SlicerKit through Swift Package Manager (the slicing engine comes prebuilt in them); a workflow moves the pinned version with a tested PR when SlicerKit publishes. For work on both at once, clone them side by side and open `Forge-dev.xcworkspace`. Packages another app needs later (Android) move out then; `PrinterKit` becomes its own library once its API settles (decision D-35 in `forge/docs/decisions/`).

## Build and run
1. Clone this repo.
2. Copy `Config/Signing.local.xcconfig.example` to `Config/Signing.local.xcconfig` and set your Team ID. Simulator builds work without it. A free Apple account (a personal team) works too: the example file has the two extra lines it needs, including your own bundle-ID prefix. The real identifiers (`app.thingforge`, `group.app.thingforge`) belong to the paid developer account, and an ID registered by another team can never move to it, so any other team builds under its own prefix. The app uses no paid-only capability (no push, no iCloud); on a personal team, time-sensitive alerts arrive as normal ones and the app needs running from Xcode again every seven days.
3. Open `Forge.xcodeproj` and run the **Forge** scheme. To work on the app and SlicerKit together, clone [SlicerKit](https://github.com/h3ckman/SlicerKit) beside this repo and open `Forge-dev.xcworkspace`.
4. Optional, a setting for your own Mac: when sessions or tests run the app or the Gallery in simulators, every crash raises a macOS crash dialog. To turn those dialogs off, run `defaults write com.apple.CrashReporter DialogType none`; to bring them back, `defaults delete com.apple.CrashReporter DialogType`, which restores the default. Crash reports are still written to `~/Library/Logs/DiagnosticReports`.

## Requirements (planned)
- Xcode 27, iOS 27; iPhone and iPad designed together
- Full features on A17 Pro / M1 and later
- Optional: a printer the app can reach (Moonraker, OctoPrint for the public beta; or none, and export the G-code). `forge/infra/pi` turns a Marlin printer into a Klipper printer on a Raspberry Pi

## License
[AGPL-3.0](LICENSE): the app links slicing engines built on libslic3r. Packages that may be used outside the app are MPL-2.0, each with its own `LICENSE`: the list is in [`Packages/README.md`](Packages/README.md). The Thingforge and Forge names and the Thingforge icon aren't licensed. Details: D-23 in `forge/docs/decisions/`. App Store and TestFlight builds: [`docs/store/compliance.md`](docs/store/compliance.md). Contributing (CLA): [`CONTRIBUTING.md`](CONTRIBUTING.md). The rules for the code: [`CONVENTIONS.md`](CONVENTIONS.md).
