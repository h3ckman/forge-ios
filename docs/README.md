# Docs

The iPhone and iPad app's docs. The plan for every Forge repo, the decisions (D-nn), and the doc rules and templates live in `forge` ([`docs/README.md`](https://github.com/h3ckman/forge/blob/main/docs/README.md), D-46). Licensed CC BY 4.0, like forge's docs.

| Doc | For |
|---|---|
| [`app-structure.md`](app-structure.md) | Tabs, navigation, layout classes, Settings |
| [`ios-app.md`](ios-app.md) | Screens and flows, the packages, what each tab does |
| [`discover.md`](discover.md) | Discover and the catalogue: CatalogKit, the sources, adding a site |
| [`workspace.md`](workspace.md) | The Workspace: Prepare mode, the plate canvas, its gestures |
| [`create.md`](create.md) | Create: the camera, modes and AI levels, measuring, the fused capture record |
| [`files-and-ar.md`](files-and-ar.md) | Quick Look previews and thumbnails, the share extension, document types, View in AR |
| [`printing-on-a-real-printer.md`](printing-on-a-real-printer.md) | What only the real printer can check in the beta's printing flow: discovery, the preflight, Upload and print, the E-stop |
| [`system-surfaces.md`](system-surfaces.md) | Notifications, the print Live Activity, App Intents and Spotlight; the seam for remote pushes |
| [`problem-reports.md`](problem-reports.md) | Problem reports: MetricKit crashes, hangs and metrics kept on the device, the Settings screen, sending, signatures, symbolicating and filing issues (forge D-60) |
| [`ai.md`](ai.md) | AI: providers (Automatic, Apple on device, Forge's own model, your own Claude), instruction sets as data, Create's template suggestions, evals |
| [`reports/ai/local-model-comparison.md`](reports/ai/local-model-comparison.md) | Which model Forge ships on device, and the eval runs behind it |
| [`reports/2026-12-13-first-launch.md`](reports/2026-12-13-first-launch.md) | The one-screen welcome: before and after for each first-launch screen, at every layout class |
| [`reports/2026-12-12-discover.md`](reports/2026-12-12-discover.md) | Discover's first version on screen: the home, a model page, Search, an Original, iPad |
| [`reports/2026-12-12-thingforge-name.md`](reports/2026-12-12-thingforge-name.md) | The Thingforge name and `app.thingforge` identifiers at runtime on iPhone and iPad, and the free-team prefix override |
| [`reports/2026-12-12-brand-tokens.md`](reports/2026-12-12-brand-tokens.md) | Brand colour tokens: before-and-after screenshots showing only the welcome badge changed |
| [`reports/2026-12-11-first-device-test.md`](reports/2026-12-11-first-device-test.md) | The first run on an iPhone: Alex's notes and a frame-by-frame review of two screen recordings, by area |
| [`snapshot-tests.md`](snapshot-tests.md) | Snapshot tests: how a screen is drawn (first frame, no sleeps), which sizes each screen snapshots, adding a screen, what the suite costs |
| [`app-size.md`](app-size.md) | The App Store download size: the budget, how CI measures it on main and on labelled pull requests, what keeps it small |
| [`guides/testflight.md`](guides/testflight.md) | TestFlight: Alex's one-time setup (App IDs, app record, API key, secrets) and running the Tester release workflow |
| [`app-store-compliance.md`](app-store-compliance.md) | App Store and TestFlight rules for an AGPL app (D-38, D-43) |
| [`store/`](store/README.md) | The App Store listing, privacy policy and label, age rating, App Review notes and demo mode, and how the screenshots are made |
| [`roadmap.md`](roadmap.md) | This repo's next work; the cross-repo gates are in forge's roadmap |
| [`plans/`](plans/README.md) | Plans for work spanning sessions; finished ones in `plans/done/` |
| [`log/`](log/) | Session entries, one file per month, newest first |

No `decisions/` yet: shared decisions are forge's; this repo adds its own (`FI-nn`) only when it needs them.

