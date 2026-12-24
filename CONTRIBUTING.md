# Contributing to Thingforge for iPhone and iPad

Thanks for looking. Thingforge is early, personal, open-source work, and help is welcome: bug reports, ideas, and code.

## Where to start
- **Issues labeled [`good first issue`](https://github.com/h3ckman/forge-ios/labels/good%20first%20issue)** are small and self-contained.
- **Printer connectors** are the best first contribution (forge D-39): each connector (OctoPrint, PrusaLink, Elegoo SDCP…) is self-contained, comes with recorded sessions, and passes PrinterKit's shared conformance tests. Steps: [`Packages/PrinterKit/README.md`](Packages/PrinterKit/README.md) › Adding a connector; the list: [forge-ios#23](https://github.com/h3ckman/forge-ios/issues/23). Use documented or community-documented APIs only and record the source and date in the connector's README. Bambu printers only through their official LAN Developer Mode; never code that defeats a vendor's authorization.
- **Printer profiles and calibration data, and translations** (the String Catalog) are welcome too.
- Before a larger change, open an issue (or comment on one) so we can agree on the shape first. Every piece of work has an issue; reference it in your commits (`Refs h3ckman/forge-ios#N`).

## How the code is organized
Start with [`AGENTS.md`](AGENTS.md) (the short guide, for people too), then [`CONVENTIONS.md`](CONVENTIONS.md) (the rules), [`docs/app/overview.md`](docs/app/overview.md) and [`Packages/README.md`](Packages/README.md). The plan for every Thingforge repo, including the decisions (`D-nn`), lives in [h3ckman/forge](https://github.com/h3ckman/forge/tree/main/docs). Slicing changes belong in [SlicerKit](https://github.com/h3ckman/SlicerKit), not here.

To build: [`README.md`](README.md), *Build and run*. Before you open a pull request, check your change against the definition of done in [`CONVENTIONS.md`](CONVENTIONS.md) (`CONV-28`); the tests are in [`docs/conventions/testing.md`](docs/conventions/testing.md), and how to run them in the [`run-tests`](.claude/skills/run-tests/SKILL.md) skill.

## License and the CLA
This repo is **AGPL-3.0-only**; the packages with their own `LICENSE` are **MPL-2.0** ([`Packages/README.md`](Packages/README.md) lists them) and must never contain AGPL-derived code. Check the license of any dependency, snippet, asset, or model before adding it (`CONV-16`).

**Outside contributions to this repo need a contributor license agreement (CLA)** (forge D-23, D-38). You keep the copyright in your work; the CLA lets the project offer the app's own code under other terms later, for example to keep it on the App Store ([`docs/store/compliance.md`](docs/store/compliance.md)). The text is the **Forge CLA**, [`CLA.md` in h3ckman/forge](https://github.com/h3ckman/forge/blob/main/CLA.md): a license grant, no assignment, one signature for every covered project. It's a draft until a lawyer has read it, and the signing bot (CLA Assistant Lite) is switched on before the first outside pull request can be merged; until then, please open an issue before sending code. (Libraries such as SlicerKit use a DCO sign-off instead of a CLA.)

## Conduct
Be kind and specific. Disagree about code, not people.

The Thingforge name and icon aren't licensed.
