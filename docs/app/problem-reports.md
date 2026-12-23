# Problem reports

**Status:** built, 2026-12-12 ([h3ckman/forge-ios#115](https://github.com/h3ckman/forge-ios/issues/115)); first real reports wait for TestFlight builds on devices · **Updated:** 2026-12-22 ([h3ckman/forge-ios#415](https://github.com/h3ckman/forge-ios/issues/415)) · Decision: forge [D-60](https://github.com/h3ckman/forge/blob/main/docs/decisions/D-60-problem-reports-on-the-device.md)

When Thingforge quits unexpectedly, stops responding, keeps the processor busy, writes too much or opens slowly, iOS hands it a MetricKit report, usually at the next launch. Thingforge keeps the report **on the device** with what the app was doing, shows it in **Settings › Help › Problem Reports**, and sends it **only when the person chooses** (forge D-24). Nothing goes automatically, so the App Store label stays *Data Not Collected* ([`store/privacy-label.md`](../store/privacy-label.md)). No third-party SDK.

## Pieces

| Piece | Where | What |
|---|---|---|
| `Diagnostics` package | [`Packages/Diagnostics`](../../Packages/Diagnostics) (MPL-2.0, no dependencies) | MetricKit's crash, hang, CPU, disk-write and launch diagnostics and the daily metrics as our own `Sendable` types; the subscriber; the context; the store with retention; signatures and summaries; signposts. Everything but MetricKit, `os` and dyld is Foundation only and is tested on Linux too |
| `ProblemReports` | [`App/Sources/ProblemReports`](../../App/Sources/ProblemReports) | Starts the subscriber at launch, keeps the context current, the screens, the after-crash offer |
| The file people send | [`spec/problem-report.schema.json`](../../spec/problem-report.schema.json), example in [`spec/examples/problem-report.json`](../../spec/examples/problem-report.json) | One report: the diagnostic with MetricKit's whole JSON, signature, summary, context |
| Scripts | [`tools/diagnostics`](../../tools/diagnostics/README.md) | `symbolicate.py` (atos with the build's dSYMs, matched by UUID) and `report_issue.py` (a received report → a new or updated issue, by signature) |
| dSYMs | the Tester release workflow | Each tester build's dSYMs zip and UUID list on its `ios-v` release ([`guides/testflight.md`](../guides/testflight.md)) |

## How a report travels
1. **Launch:** `ProblemReports.shared.start()` is the first line of `ForgeApp.init`. It only registers with `MXMetricManager`; reading the app's binary UUIDs, the engine version and the stored reports waits for a utility-priority task.
2. **While the app runs**, a small context is recorded whenever it changes (tab, the plate's Prepare or Preview, Settings, the printer connector's kind, AI choice, tips, demo mode), as a timeline of the last 64 in `Application Support/Diagnostics/context.json`.
3. **Delivery:** MetricKit calls the subscriber on its own queue at the next launch (crashes, hangs) or once a day (metrics). The JSON is decoded there; one bad entry is skipped and counted, the rest kept. Each diagnostic is matched with the context **of its time and build** (the newest entry at or before the payload's time), not the one at delivery. `pastDiagnosticPayloads` repeats recent payloads, and each report's id is a hash of its JSON and time, so it's kept once.
4. **Storage:** `Application Support/Diagnostics/reports/` and `metrics/`, excluded from backups, kept 30 days or 10 MB together, oldest first.
5. **The person** sees the list, opens one, reads it (the raw report is behind a disclosure), and sends it with the share sheet or **Email to Thingforge** (`support@thingforge.app`, the report attached and its text as the body), or deletes it.
6. **On our side:** `symbolicate.py` names our frames with the build's dSYMs; `report_issue.py` files or updates the issue for its signature.

## The screen
Settings › Help › **Problem Reports** (always there, with or without tips, printers or projects; D-36):
- **The list:** one row per problem (reports with the same signature and kind are grouped, "3 times"), newest first, new ones in semibold; swipe to delete, **Delete All** in the toolbar with a confirmation. Empty, it explains what will appear and that nothing is sent.
- **Offer to Send After a Crash**, off by default. On, a new real crash (never a simulated one) opens its report as a sheet at the next launch, with Send, Email and Delete; its close button is **Not Now**.
- **Performance**, when iOS has sent daily metrics: typical and slow open times, resume time, pauses, peak memory, closes by iOS, and our own intervals (slicing, profiles, printer connection, Discover, launch setup) with their typical durations.
- **A report:** the summary in words ("Thingforge stopped responding for 4.2 s on Prepare"), the likely cause in plain words, when, how often, duration or exception; *What Thingforge Was Doing* (screen, printer connection's kind, demo mode, version, device, system); the top eight frames with our own binaries in semibold and the signature; **Raw Report**; Send Report…, Email to Thingforge, Delete.
- Standard `Form`, `NavigationLink`, `ShareLink`, `confirmationDialog`; snapshot-tested at compact, expanded and compact with accessibility text (`App/Tests/ProblemReportsTests.swift`, `Snapshots/problem-reports-*`).

## What the context may hold
Versions, the build, the app's binary UUIDs and names, the hardware model identifier, the OS version, and fixed tags written as literals in [`ReportContextTags.swift`](../../App/Sources/ProblemReports/ReportContextTags.swift) (the Library tab is `library`; reports from earlier versions say `projects`, shown as Library too). **Never** file, project or printer names, addresses, keys or typed text. The types enforce it: tags are `StaticString`s checked against `[a-z0-9._-]`, and the free-text setters only take versions (one to three numbers, so no IP address), model identifiers and OS versions in their usual shapes. `ContextTests` (package) feeds every setter names, paths, addresses and keys; `ProblemReportsTests.contextPrivacy` (app) checks the recorded file after a session with a named printer.

MetricKit's own JSON can hold an Objective-C exception's message, which an Apple framework writes; the person sees the whole raw report before sending.

## Signposts
`Signposts.begin("slice.run", .slicing)` and friends call `mxSignpost`, which is an ordinary signpost on a MetricKit log handle: Instruments and `xctrace` show it, and the daily metrics carry its count, durations, CPU and memory. Marked so far: `launch.setup`, `slice.run`, `profiles.load`, `printer.connect`, `catalogue.home`. The names follow forge D-54's `area.stage` style; when PerfKit's `PerfTrace` exists, `Signposts` becomes its MetricKit sink.

## Testing it
- `swift test` in `Packages/Diagnostics` (also on Linux in the Portable packages workflow): decoding against our simulated payload for current iOS, a damaged payload, and Meter's real and simulated ones ([`third_party/meter`](../../Packages/Diagnostics/Tests/DiagnosticsTests/Fixtures/third_party/meter/README.md)); formats; privacy; the timeline; retention; signatures (checked against the Python script's values); summaries; metrics.
- `python3 -m unittest discover -s tools/diagnostics`.
- In the app: Settings › Developer › **Add Sample Problem Reports**; or run from Xcode on a device and use **Debug › Simulate MetricKit Payloads** (simulated payloads are never offered after a crash). Real reports come only from a device, a launch after the problem.

## Compared with Meter
[ChimeHQ/Meter](https://github.com/ChimeHQ/Meter) (BSD-3-Clause, dormant since 0.6.0) was studied, not used. Taken: the payload shape and its OS quirks (dates with and without a zone; iOS 14/15 writing the load address as the offset; `UInt64` addresses, Meter#11; optional `Frame` fields, Meter#13; simulated payloads recognised by `testBinaryName`), and its test payloads as test data. Better here: value types that are `Sendable` under Swift 6; decoding that never fails a whole payload; launch diagnostics and metrics read, durations and sizes parsed into numbers (Meter keeps `hangDuration` private, Meter#7); the raw JSON kept; context, storage, retention, signatures and summaries, which Meter doesn't have; symbolication off the device with dSYMs instead of `dladdr`, which can't name our code in a stripped build; UUIDs read in Swift, without an Objective-C target; tests on Linux.
