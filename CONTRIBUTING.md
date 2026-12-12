# Contributing to Thingforge for iPhone and iPad

Thanks for looking. Thingforge (built on Forge, the internal name) is early, personal, open-source work, and help is welcome: bug reports, ideas, and code.

## Where to start
- **Issues labelled [`good first issue`](https://github.com/h3ckman/forge-ios/labels/good%20first%20issue)** are small and self-contained.
- **Printer connectors** are the best first contribution (forge D-39): each connector (OctoPrint, PrusaLink, Elegoo SDCP…) is self-contained, comes with recorded sessions, and passes PrinterKit's shared conformance tests. Steps: [`Packages/PrinterKit/README.md`](Packages/PrinterKit/README.md) › Adding a connector; the list: [forge-ios#23](https://github.com/h3ckman/forge-ios/issues/23). Use documented or community-documented APIs only and record the source and date in the connector's README. Bambu printers only through their official LAN Developer Mode; never code that defeats a vendor's authorization.
- **Printer profiles and calibration data, and translations** (the String Catalog) are welcome too.
- Before a larger change, open an issue (or comment on one) so we can agree on the shape first. Every piece of work has an issue; reference it in your commits (`Refs h3ckman/forge-ios#N`).

## How the code is organised
Read [`CLAUDE.md`](CLAUDE.md) (it's the short guide for people too), [`docs/ios-app.md`](docs/ios-app.md) and [`Packages/README.md`](Packages/README.md). The plan for every Forge repo, including the decisions (`D-nn`), lives in [h3ckman/forge](https://github.com/h3ckman/forge/tree/main/docs). Slicing changes belong in [SlicerKit](https://github.com/h3ckman/SlicerKit), not here.

To build: clone, copy `Config/Signing.local.xcconfig.example` to `Config/Signing.local.xcconfig` and set your Team ID (simulator builds work without it), open `Forge.xcodeproj`, and run. Files you add under `App/Sources` or `App/Tests` join their target on their own.

Before you open a pull request: the `Forge` scheme's tests pass (⌘U), the portable packages' `swift test` passes, new screens have previews at every layout class (iPhone and iPad), user-facing text is in the String Catalog, and every new source file starts with its SPDX line.

## Licence and the CLA
This repo is **AGPL-3.0-only**; the packages with their own `LICENSE` (`ForgeCore`, `PrinterKit`, `ProjectFormat`, `ForgeTokens`, `CaptureKit`) are **MPL-2.0** and must never contain AGPL-derived code (forge D-23). Check the licence of any dependency, snippet, asset, or model before adding it.

**Outside contributions to this repo need a contributor licence agreement (CLA)** (forge D-23, D-38). You keep the copyright in your work; the CLA lets the project offer the app's own code under other terms later, for example to keep it on the App Store ([`docs/app-store-compliance.md`](docs/app-store-compliance.md)). The text is the **Forge CLA**, [`CLA.md` in h3ckman/forge](https://github.com/h3ckman/forge/blob/main/CLA.md): a licence grant, no assignment, one signature for every covered project. It's a draft until a lawyer has read it, and the signing bot (CLA Assistant Lite) is switched on before the first outside pull request can be merged; until then, please open an issue before sending code. (Libraries such as SlicerKit use a DCO sign-off instead of a CLA.)

## Conduct
Be kind and specific. Disagree about code, not people.

The Forge name and logo aren't licensed.
