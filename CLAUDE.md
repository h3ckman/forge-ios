# CLAUDE.md — forge-ios

Instructions for Claude Code in the iPhone and iPad app repo. The plan for every Forge repo lives in `../forge/docs/`; this file covers what's specific to the app.

## Start of every session
- Start here and add the platform repo: `claude --add-dir ../forge` (and `../SlicerKit` for slicing work), with `CLAUDE_CODE_ADDITIONAL_DIRECTORIES_CLAUDE_MD=1` so their `CLAUDE.md` files load.
- Run `/kickoff` from `forge` (`../forge/.claude/skills/kickoff/SKILL.md`): read the docs, check them against this machine, and write your interpretation, plan, and doubts in plan mode before changing anything. Order of work across repos: `../forge/docs/guides/working-with-claude.md`.
- Read first: `../forge/docs/decisions/README.md` (especially D-25, D-29, D-33, D-35, D-39, D-43), `docs/ios-app.md`, `../forge/docs/ui-design.md`, and `docs/app-structure.md` here.

## What lives where (D-35)
- **This repo:** the Xcode project, app extensions (widgets, Live Activity, share extension), **every Swift package the app uses** in `Packages/` (portable: `ForgeCore`, `PrinterKit`, `ProjectFormat`, `ForgeTokens`; Apple-only: `ForgeUI`, `ProjectStore`, `CaptureKit`, `ModelViewer`, `DesignKit`, `HubClient`, `LiveActivityShared`), `spec/` (JSON Schemas + examples), `design/` (tokens, domain icons), the String Catalog, app docs in `docs/`.
- **`forge`** (`../forge`): the plan (`docs/`), the Pi setup, and later the hub with its `api/openapi.yaml`, profiles, and the catalogue's Featured list.
- **SlicerKit** (`../SlicerKit`): slicing. Slicer changes happen there, never here.
- This app depends on **tagged releases** of SlicerKit (`upToNextMinor`, pinned in `Package.resolved`). `Forge-dev.xcworkspace` adds the local `../SlicerKit` checkout as an override for work that spans both. No submodules. Packages move out of `Packages/` only when a second app needs them (D-35).

## Working agreements
- **Use as much or as little as you want (D-36):** each tab and feature works alone and in any combination. Discover, the model viewer, scanning, and slicing work with no printer configured; the Printer tab works with no projects folder; first run asks what the person wants to do and every setup step is skippable and happens when a feature first needs it. Test every feature with the others absent. Printers come through connectors (D-39): export with no printer at all, Moonraker (stock Klipper printers or any Pi), OctoPrint, later others; a Pi with Klipper is an upgrade, never a requirement.
- **Track the work in GitHub (D-37, `forge` `docs/guides/github.md`):** every chunk of work has an issue in the repo where it lands (template, labels, milestone, the "Forge" Project), opened or found before the work starts. Commit messages reference it (`Refs h3ckman/<repo>#N`; `Fixes …` when it's done), the log entry and any decision link it, and it closes with a short outcome comment. Commits, issues, docs, and the log tell the same story. Do it with `~/Development/forge/tools/github/track.py` (open, start, note, close); Claude's `track-work` skill has the steps and the formats.
- **Keep the repos in sync:** when a change here affects another repo (forge, forge-ios, forge-android, SlicerKit: docs, decisions, paths, shared settings), update that repo in the same session and say so in forge's `docs/log/`.
- **Decisions, roadmap, session log** are kept in `forge`: update `../forge/docs/decisions/README.md`, tick `../forge/docs/roadmap.md`, and append to `../forge/docs/log/` at the end of every session, even when only this repo changed.
- **Tabs:** Discover · Create · Projects · Printer + Search; Settings from a toolbar button (D-33, `docs/app-structure.md`).
- **iPhone and iPad together (D-25):** no screen ships with only one layout; lay out by window size class (compact / medium / expanded / large, plus compact height), never by device idiom; preview and snapshot-test at every class.
- **Look around before designing:** before a screen or control, review how other apps handle it on the web and mobile (Fluidd, Mainsail, Mobileraker, OctoApp, Bambu Handy, OrcaSlicer…) and record what we take in `../forge/docs/research/ux-landscape.md`.
- **System components first:** `TabView`, `NavigationSplitView`, `.inspector`, sheets, toolbars. Custom chrome only on the 3D canvas.
- **On device and private by default (D-24):** every core flow works without the hub, the Mac, or a cloud model.
- **No slicer setting names in app code:** they come from the engine's schema or SlicerKit's common settings. Only the app target imports engine packages; everything else sees `any SlicingEngine`.
- **Portable packages stay portable:** `ForgeCore`, `PrinterKit`, `ProjectFormat`, `ForgeTokens` use Foundation and Swift concurrency only and build on Linux in CI, so Android can reuse them (D-29).
- **Ask Alex before:** anything that moves the printer or starts a print, editing `printer.cfg`/`moonraker.conf` on the real printer, flashing firmware, spending on paid APIs, creating GitHub repos, publishing releases, TestFlight builds or App Store submissions, posting anywhere public (Claude drafts, Alex posts, D-43), or contacting upstream maintainers.

## Conventions
- Xcode 27, deployment target iOS 27, Swift 6 language mode (strict concurrency).
- SwiftUI + Observation (`@Observable`): sidebar-adaptable `TabView`, `NavigationSplitView`, `.inspector`, sheets with detents; `WorkspaceLayout` in `ForgeUI` computes the layout class from the window width.
- **Projects:** `ProjectFormat` (from `forge`) defines folders, `forge.json`, and slice records; `ProjectStore` resolves the root in order: Alex's chosen folder (security-scoped bookmark) → the app's iCloud container `Documents/` (public document scope; *iCloud Drive › Forge*) → the local Documents folder (*On My iPhone › Forge*). Projects are inferred: a folder with models or G-code is a project, a folder of folders is a group, loose root files are "Unsorted". Use `NSFileCoordinator` for writes, notice changes (`NSMetadataQuery` for the app container, `NSFilePresenter` + rescan for a chosen folder), and download evicted files before reading. SwiftData is only an index. Forge never moves, renames, or deletes the user's files (D-12).
- **Discover (D-33):** imported models keep source URL, author, and license in `forge.json`; licenses show on cards and exports; No-Derivatives models stay out of Design. No catalogue-site API keys in the app binary.
- **Slicing:** `SlicingSession(engine:plate:configuration:)` behind a small seam (tests use a fake `SlicingEngine`); the engine comes from the plate's slicer choice; common settings via `configuration.common`, the rest rendered from `engine.settingsSchema`; `configuration.carried(to:)` when switching slicers; call `estimate()` before big plates; attach `session.progress` to a `BGContinuedProcessingTask` when a slice outlives the foreground; record engine id, version, and profile hashes in `slice.json`; release big buffers before Object Capture reconstruction. One engine at a time. Full features on A17 Pro / M1 and later (D-26).
- **Printers (D-39):** the app sees `any PrinterConnection` plus capability protocols (`JobControlling`, `EmergencyStopping`, …) and a neutral `PrinterSnapshot`; it asks for a capability, never a connector type, and Klipper names stay inside the Moonraker connector. Refactor in progress: `docs/plans/printerkit-connectors.md` (today's code still has `PrinterHost`/`MoonrakerHost`). Networking with `URLSession` async/await and `URLSessionWebSocketTask`. Remote starts go through the preflight checklist (D-17), built from the connector's capabilities; E-stop only where the stop is immediate (`printer.emergency_stop`, never a queued `M112`). Bambu only through its LAN Developer Mode, opt-in; never defeat a vendor's authorization.
- **Generated code:** `HubClient` from the hub's `api/openapi.yaml` (in `forge`) (`swift-openapi-generator`); token values come from `ForgeTokens`. Never hand-edit generated code.
- **Strings:** the String Catalog only; no hard-coded user-facing text. It's the source for Android and web strings later.
- **Tests:** Swift Testing. Connectors through PrinterKit's mock `Transport` and recorded sessions (the printer conformance kit, D-39); `pk-probe` (read-only) against a real printer. Slicing correctness is tested in SlicerKit; the app uses a fake engine plus one smoke test with the real engine. Previews and snapshot tests at every layout class and a large accessibility text size.
- **Comments in code say how it is and why, or nothing.** No history, status, plans or "changed from X" notes in functional code: those belong in commits, issues, `docs/plans/`, logs and decisions. A comment may link the issue or decision that explains a non-obvious *why*.
- **Secrets:** Keychain only. Signing identity (Team ID, bundle-ID prefix) in a gitignored local config, never committed.

## Hard constraints
- **Commercial option (D-38):** this app might be sold later (never SlicerKit). Keep the engine behind SlicerKit's ABI so another engine can replace Orca's; outside contributions need the CLA (D-23, `CONTRIBUTING.md`). App Store and TestFlight: `docs/app-store-compliance.md` (D-38, D-43); Alex confirms before the first submission.
- **License (D-23):** this repo is **AGPL-3.0** (the app links the engine packages); `ForgeCore`, `PrinterKit`, `ProjectFormat`, `ForgeTokens`, and `CaptureKit` are **MPL-2.0** with their own `LICENSE` and must never contain AGPL-derived code. Every source file starts with its SPDX line. Check the license of every new dependency, snippet, asset, or model against D-23 before it lands. The Licenses screen includes each engine package's `NOTICE.md`. SF Symbols only in Apple-platform UI.
- **Commits carry no Claude attribution:** no `Co-Authored-By: Claude` trailer or similar lines in commit messages or PR descriptions (Alex, 2026-12-09).
- **Public-repo hygiene:** never commit secrets (API keys, APNs `.p8`, Moonraker keys, Tailscale keys), signing identity, or personal network details (tailnet names, LAN ranges, IPs, serial-device IDs).
- **Units/axes:** millimeters and Z-up internally. Object Capture/USD output is Y-up in meters; convert (×1000, rotate −90° about X) before writing STL.

## Commands
- Generate the Xcode project (XcodeGen, `brew install xcodegen`): `scripts/generate.sh` (writes the gitignored `Forge.xcodeproj` from `project.yml`). Signing: copy `Config/Signing.local.xcconfig.example` to `Config/Signing.local.xcconfig`.
- Build for the simulator: `xcodebuild -project Forge.xcodeproj -scheme Forge -destination 'generic/platform=iOS Simulator' build`
- Package tests (also on Linux for the portable ones): `swift test --disable-sandbox` in `Packages/<Name>` (`--disable-sandbox` only because Claude's sandbox blocks SwiftPM's own)
- Run and look at the app: the iOS Simulator tools (they run outside Claude's sandbox).
- **Inside Claude's sandbox only:** add `-IDEPackageSupportDisableManifestSandbox=YES -IDEPackageSupportDisablePluginExecutionSandbox=YES 'OTHER_SWIFT_FLAGS=$(inherited) -disable-sandbox' CODE_SIGNING_ALLOWED=NO -derivedDataPath $TMPDIR/dd` to `xcodebuild` (SwiftPM and SwiftUI's macros otherwise try to start their own sandboxes, which can't nest). Not needed in a normal terminal or CI.
- Plans: Phase 1 in forge `docs/plans/phase-1.md`; app-only plans in `docs/plans/`.

## Definition of done
Builds and tests pass · previews and snapshots at every layout class · docs updated (`docs/` here, decisions/roadmap/session log in `forge`) · no secrets in the diff · license notices intact · `forge`/SlicerKit version bumps noted in the session log.
