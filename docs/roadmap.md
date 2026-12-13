# Roadmap

**Status:** working toward the public beta on TestFlight (forge D-43); slicing on the device works, 2026-12-11. The gates (G1, beta, store) and the cross-repo phases are in forge's [`docs/roadmap.md`](https://github.com/h3ckman/forge/blob/main/docs/roadmap.md); this file is the app's own next work. Every line has an issue before work starts (D-37).

## The public beta bar (D-43)
Import → place, orient and scale → slice on the device with Orca → layer preview → send through Moonraker or OctoPrint, or export → the Printer tab → projects with slice records.
- [x] Import STL, 3MF and OBJ; Prepare mode on the plate canvas, with a stand-in slicer ([#12](https://github.com/h3ckman/forge-ios/issues/12), PR [#15](https://github.com/h3ckman/forge-ios/pull/15))
- [x] Slice on the device: SlicerKit 0.0.1's Orca engine behind `PlateSlicing`, replacing the stand-in ([#33](https://github.com/h3ckman/forge-ios/issues/33))
- [x] SlicerKit 0.0.2: `GCodeGuard` before sending, `estimate()`, common settings (layer height, infill, supports), per-object placement, the settings hash in `slice.json` ([#51](https://github.com/h3ckman/forge-ios/issues/51))
- [x] Preview mode: SlicerKit's `GCodePreview` in the Workspace with the token palette ([#33](https://github.com/h3ckman/forge-ios/issues/33)); sharing the plate canvas's camera is still open
- [x] Printer connectors with capabilities: Moonraker, OctoPrint, Export ([#9](https://github.com/h3ckman/forge-ios/issues/9), [#10](https://github.com/h3ckman/forge-ios/issues/10), PR [#13](https://github.com/h3ckman/forge-ios/pull/13))
- [x] Saved printers and Bonjour discovery ([#18](https://github.com/h3ckman/forge-ios/issues/18), PR [#24](https://github.com/h3ckman/forge-ios/pull/24)); *No printers found* explains zeroconf ([#27](https://github.com/h3ckman/forge-ios/issues/27)). Seen on Alex's printer: [`printing-on-a-real-printer.md`](printing-on-a-real-printer.md)
- [x] The preflight (D-17) from capabilities, then Upload and print, with errors that say what to do ([#19](https://github.com/h3ckman/forge-ios/issues/19), PR [#24](https://github.com/h3ckman/forge-ios/pull/24)); first real print with Alex: [`printing-on-a-real-printer.md`](printing-on-a-real-printer.md), recorded in [#22](https://github.com/h3ckman/forge-ios/issues/22)
- [ ] Recorded sessions from real printers, a real OctoPrint among them ([#22](https://github.com/h3ckman/forge-ios/issues/22))
- [x] Projects with slice records: `slice.json` and `hardware.md` in `<iteration>/slices/`, schema in `spec/slice.schema.json` ([#33](https://github.com/h3ckman/forge-ios/issues/33))
- [x] The App Store size measured on every pull request and kept in budget: 100 MB worst-case download, Apple's cellular limit 200 MB ([#53](https://github.com/h3ckman/forge-ios/issues/53), [`app-size.md`](app-size.md)); next: strip the Orca engine in SlicerKit's release and trim its bundled profiles
- [x] The app is named Thingforge and every identifier is `app.thingforge` (forge D-58, [#87](https://github.com/h3ckman/forge-ios/issues/87))
- [ ] TestFlight from CI: the Tester release workflow archives, signs and uploads, then makes the `ios-v` release; waits for Alex's setup in [`guides/testflight.md`](guides/testflight.md) ([#92](https://github.com/h3ckman/forge-ios/issues/92))
- [x] Problem reports: MetricKit crashes, hangs and daily metrics kept on the device, Settings › Help › Problem reports, sent only by the person; dSYMs on every tester release, `tools/diagnostics` to symbolicate and file issues (forge D-60, [#115](https://github.com/h3ckman/forge-ios/issues/115), [`problem-reports.md`](problem-reports.md)); next: the daily App Store Connect diagnostics job, once Alex's API key is in place
- [ ] A Licenses screen with each engine package's `NOTICE.md`, now that the app links OrcaSlicer (before TestFlight)
- [x] App Store readiness without the Apple account: demo mode (sample projects, a simulated printer), screenshot UI tests, privacy policy and label (Data Not Collected), export compliance, listing drafts in [`store/`](store/README.md) ([#93](https://github.com/h3ckman/forge-ios/issues/93)); Alex approves and enters them
- [ ] The plate canvas checked on a real iPhone and iPad: Pencil, trackpad, big meshes ([#14](https://github.com/h3ckman/forge-ios/issues/14))
- [ ] The plate on ViewportKit's wgpu renderer (forge D-56 step 5): behind Settings › Developer, waiting for Alex's device check ([#94](https://github.com/h3ckman/forge-ios/issues/94), [`plate-wgpu-device-gate.md`](plate-wgpu-device-gate.md)); then the default, and `CanvasScene` goes

## Phase 1 leftovers ([#2](https://github.com/h3ckman/forge-ios/issues/2))
- [x] Design tokens: DTCG files (in forge `design/tokens`), the Swift generator, first shared components ([#25](https://github.com/h3ckman/forge-ios/issues/25), PR [#30](https://github.com/h3ckman/forge-ios/pull/30))
- [x] The guidance framework (forge D-49): TipKit tips from guide content, `WalkthroughSheet`, help pages, Settings › Show tips ([#31](https://github.com/h3ckman/forge-ios/issues/31))
- [x] App guides, the first paths: the overlay, the first-launch welcome, the tour, first tips in Printer, Create, the Workspace and the printer doctor; content from forge with a CI check ([#45](https://github.com/h3ckman/forge-ios/issues/45))
- [ ] The printer setup walkthrough (D-48), help pages in Spotlight and Search, Forge's own model in the welcome (#42)
- [x] Discover v1: the home over CatalogKit (Featured NASA models, Simple shapes, Recent projects, Saved, categories, model pages with fit), Add to Projects with source, author and licence kept, Search across catalogue sources and projects (D-33, [#106](https://github.com/h3ckman/forge-ios/issues/106), [#107](https://github.com/h3ckman/forge-ios/issues/107), [#108](https://github.com/h3ckman/forge-ios/issues/108), [`discover.md`](discover.md)); next: on-device estimates, Print from the model page, sites through their APIs (forge D-59)
- [x] The current-print bar above the tab bar ([#137](https://github.com/h3ckman/forge-ios/issues/137), [`app-structure.md`](app-structure.md))

## After the beta bar
- [ ] Tabs and navigation reworked: Library, scoped Search, Create's typing path and full-screen camera, the describe field fix (draft plan [`plans/navigation-rework.md`](plans/navigation-rework.md), [#119](https://github.com/h3ckman/forge-ios/issues/119))
- [x] Create, two goals: Part · Scan in place of the five modes, the typing page first (no camera permission until the camera is chosen), the camera page's four rows, full screen, *Undo* while measuring, the panel titled with the description (D-45 update, [#144](https://github.com/h3ckman/forge-ios/issues/144), [`create.md`](create.md)); next: depth you can see and the review before building (session E)
- [x] Create, first version: camera first, mode carousel, AI levels and labels, LiDAR and typed measurements fused into `capture.json` (D-45, [#17](https://github.com/h3ckman/forge-ios/issues/17), PR [#37](https://github.com/h3ckman/forge-ios/pull/37))
- [x] Scan to printable model with no AI: on-device reconstruction, repair, flat base, scale, STL/3MF with a replayable recipe, into the Workspace ([#40](https://github.com/h3ckman/forge-ios/issues/40))
- [x] Files and AR: Quick Look previews and thumbnails for STL, 3MF, OBJ and G-code, the share extension into projects, *Open in Forge* from Files, View in AR from the Workspace ([#47](https://github.com/h3ckman/forge-ios/issues/47), [`files-and-ar.md`](files-and-ar.md))
- [ ] Files and AR on real devices: Quick Look in Files, Mail and Messages; AR on a table through AR Quick Look ([#65](https://github.com/h3ckman/forge-ios/issues/65)); then *check fit* against the real object ([#47](https://github.com/h3ckman/forge-ios/issues/47) follow-up)
- [ ] Create on real devices: LiDAR tolerances, Object Capture and reconstruction end to end (D-45, #40)
- [x] The AI layer: instruction sets as data, `AIProvider`, on device and your own Claude key, evals, template suggestions in Create (*Suggest values*) (D-51, [#38](https://github.com/h3ckman/forge-ios/issues/38))
- [x] Forge's own on-device model: Qwen3.5 2B in llama.cpp, picked on the evals, downloaded on demand, Automatic selection (D-51, [#42](https://github.com/h3ckman/forge-ios/issues/42)); still to do: measurements on a 4 GB iPhone, the Apple-hosted asset pack
- [ ] Create with AI, the rest: building parts from templates (`DesignKit`), an AI conversation behind *Answer a few questions*, Lead's own flow, photo facts (D-45, D-09)
- [x] Printer doctor, the checks (forge D-50, [#36](https://github.com/h3ckman/forge-ios/issues/36)): job end cause, heater glitches and swings, MCU timing from the history and logs; health card, job summary, preflight warning, log viewer
- [ ] Printer doctor next: early warnings from live data while printing, more checks (host load, under-voltage, restarts, unknown commands), fixes through app-guides walkthroughs (D-49), AI explanations through D-51's providers
- [ ] More connectors: PrusaLink, then Elegoo SDCP and Bambu LAN ([#23](https://github.com/h3ckman/forge-ios/issues/23))
- [x] System surfaces, first version: print notifications, the Live Activity and Dynamic Island, App Intents with App Shortcuts, printer and project entities in Spotlight ([#46](https://github.com/h3ckman/forge-ios/issues/46), [`system-surfaces.md`](system-surfaces.md))
- [ ] System surfaces next: remote pushes through the hub (forge D-13, opt-in), widgets and a Control Center control, notification actions, a check on a real iPhone
