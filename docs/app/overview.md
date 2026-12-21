# The app

_Target: iOS 27 on iPhone 18 Pro and iPad (designed together, D-25), Xcode 27, Swift 6. Status: kept current; each section says what's built and what's later. Adaptive layouts: `../forge/docs/ui-design.md`; what later platforms share: `../forge/docs/platforms.md`._

## Name and identifiers (forge D-58)
People see **Thingforge**: the Home Screen name, permission prompts, Siri and Shortcuts (`.applicationName`), the share sheet, widgets and help. The repo, modules, targets, schemes, folders and the `forge://` URL scheme keep the name Forge from before the rename; people never see it. Every identifier is built from `FORGE_BUNDLE_PREFIX = app.thingforge` in `Config/Base.xcconfig`: the app is `app.thingforge`; its extensions `app.thingforge.widgets` (widgets and the Live Activity), `.share`, `.preview` and `.thumbnail`; the app group `group.app.thingforge`; the iCloud container `iCloud.app.thingforge`. Keychain items use the app's default access group. Only the paid developer account registers these: every other team, a free Personal Team included, sets its own prefix in the gitignored `Signing.local.xcconfig`, which `Base.xcconfig` includes last so it wins.

## Navigation
Tabs, Settings, the current-print accessory, Discover's screens and the `forge://` links: [`app/navigation.md`](navigation.md).

## Public beta (TestFlight) bar (D-43)
Much smaller than 1.0, and it comes right after G1: import STL/3MF/OBJ → place, orient and scale → slice on the device with Orca → layer preview → send through **Moonraker or OctoPrint**, or **export** (D-39 tiers 0–1) → the Printer tab → projects with slice records. Discover beyond links, scanning, model creation, the hub and PrusaSlicer come in later betas. Tracked as the [Public beta (TestFlight)](https://github.com/h3ckman/forge-ios/milestone/3) milestone. Before the first public post: the name, the Apple Developer Program, the launch kit, and `CONTRIBUTING.md` (forge D-43); the AGPL and App Store position is in [`store/compliance.md`](../store/compliance.md).

## First run: pick what you want (D-36)
Nothing is required up front. The first screen is one welcome (what Thingforge does, the privacy line, Continue: [`components.md`](../ui/components.md), forge D-49) and then Discover. Each step below happens the first time a feature needs it (the Printer tab offers "Connect a printer"; saving a project asks for a folder; slicing asks for a printer profile, which can be a generic one with no printer connected) and every step can be skipped and done later from Settings. The steps, where they come up:

1. **Printer tab, empty**: what printer control needs (any printer a connector reaches, or none at all with export; away from home: Tailscale).
2. **Find the printer** (D-39): discovered on the network (Bonjour for Moonraker, OctoPrint and PrusaLink; SSDP and UDP probes for others later), a Tailscale name, a manual URL, or a QR code; or "No network: export the G-code". The connector's probe (Moonraker: `server.info`) shows the firmware, its state, and the printer model, which proposes the machine profile.
3. **Authorize**, per connector: Moonraker API key (paste or scan a QR code; Moonraker ships a script to fetch it) or JWT login if Moonraker users are enabled; OctoPrint's application-key flow or an API key. Stored in the Keychain.
4. **Confirm hardware**: Ender 3 Pro, V1.1.5 board on Klipper, 0.4 mm nozzle, all-metal hotend, Bowden + Capricorn, metal extruder, glass bed, PLA+.
5. **Profiles**: pick the default machine/process/filament profiles (bundled from `profiles/`).
6. **Storage**: nothing to choose: new projects save on the device (*On My iPhone › Thingforge*), iCloud Drive is offered after the first save, and folders such as *iCloud Drive › Documents › Interests › 3d Printing* are added from Library (adopted in place, nothing moved; forge D-12 rev 6).
7. **Pair the hub** (once Phase 3 exists): scan the QR code from `forge-hub pair`.
8. **Notifications**: alerts + Live Activities.
9. **Optional calibration**: print a clearance-coupon fit test (like the turntable's 0.15–0.40 mm posts) and record the best fit per material. This becomes the default tolerance for designed parts.


## Create tab
Opens to the **camera** with overlays (forge D-45; built, [`create.md`](../features/create.md)): describe the part, prompts for the dimensions that matter, tap-to-measure with LiDAR, photos, Object Capture, import. Every dimension shows its source and confidence; Save writes a new project with `captures/<timestamp>/capture.json`. The flows below start from that view.

### Import file
Two ways in, for STL, 3MF, OBJ and G-code ([`files-and-ar.md`](files-and-ar.md)); SCAD isn't taken yet, and Library lists a SCAD file without opening it:
- **Save to Thingforge** (the share extension, which also takes USDZ, links to such files and model pages) saves into a new or existing project in Library and opens nothing; the app then offers Show in Library.
- **Thingforge's icon** in the share sheet of Files, Mail or AirDrop opens the file in place, copying nothing: a model on a new plate, G-code in the G-code viewer.

### Slice (on device, via SlicerKit)
Happens in the Workspace: on iPad the plate, settings, and results sit side by side; on iPhone the canvas fills the screen and settings live in a bottom sheet.
1. **Plate** (built: forge-ios#12, [`workspace.md`](../features/workspace.md)): Sampo3D's wgpu view of the 235×235 bed and build volume; move, rotate, scale with gizmos, snapping, and exact numbers; Lay Flat (automatic or pick a face); center; drop to bed (objects always rest on it); arrange; undo/redo; fit warning if outside the volume. Later: overhang tint.
2. **Slicer and profiles**: the slicer (OrcaSlicer; PrusaSlicer after G2; default from Settings), machine (Ender 3 Pro), process (e.g., 0.12 Detail, 0.20 Standard), filament (PLA+…). Common settings inline, the same for every slicer: layer height, walls, infill %, supports (off/auto/tree), brim/skirt, seam, temperatures. **All settings** below, rendered from the slicer's own schema (groups, labels, limits, search). Switching slicers carries the plate and common settings over and shows what didn't carry (`../forge/docs/ui-design.md`).
3. **Slice**: a memory check first for big plates (SlicerKit `estimate()`); progress with stage text ("Slicing layers → Generating supports → Writing G-code"); cancel anytime; leaving the app keeps it going (system progress via `BGContinuedProcessingTask`, a notification when done).
4. **Result**: time, grams/meters, layers, warnings, and which slicer made it; thumbnail; **G-code preview** with a layer scrubber (color by feature type, the same colors for every slicer). On iPad, **Compare** puts two slices side by side with linked cameras and scrubbers, including the same plate in two slicers.
5. **Print**: preflight sheet (D-17, asking only what the connector can check) → upload through the connector (`FileUploading`; Moonraker: checksum + `print=true`) → Printer tab. "Save only" uploads without starting. With no connection (tier 0) this step is **Export**: Files, an SD-card reader, the share sheet, AirDrop; the hardware snapshot is still recorded.
6. **Provenance**: writes `slices/<timestamp>_<engine>-<version>_<process>_<filament>/` with `model.gcode`, `slice.json`, and `hardware.md` into the iteration. When Forge saves a 3MF, it also writes the provenance (project, iteration, parent, engine and profile hashes) into the 3MF's metadata under a Forge namespace, so the history travels into desktop slicers (D-42). `forge.json` and `slice.json` stay the source of truth until spike S17 shows whether OrcaSlicer, PrusaSlicer and Bambu Studio keep it on re-save.

Object labels are on (exclude-object, where the connector has `ExcludingObjects`, can cancel one failed part); thumbnails are embedded (Fluidd and Mobileraker show them).

### Scan (guided Object Capture)
1. **Tips sheet**: diffuse light, plain contrasting background, matte/textured surface (painter's tape, chalk, or developer spray on shiny/plain parts), fixed zoom.
2. **Pick a goal**: *Quick* (on-device model now) or *Detailed* (phone captures, Mac reconstructs at `.raw`/`.full`). See `../forge/docs/scanning.md`.
3. **Capture**: `ObjectCaptureView` + `ObjectCaptureSession` (check `isSupported`); bounding box → orbit passes → flip prompt. Detailed mode turns on over-capture and a checkpoint directory.
4. **Coverage check**: on-device `.reduced` reconstruction; preview with a bounding-box readout in mm.
5. **Save** the capture folder to `captures/<timestamp>/` in the project. Detailed mode adds a `request.json` for the Mac helper, which picks the capture up through iCloud; the app shows "Waiting for Mac…" until `model_raw.usdz` appears next to it (push when ready).
6. **Scale check**: measure one feature with calipers → compare → offer a scale fix.
7. **Convert & repair**: ModelIO → STL (×1000, Y-up → Z-up) → repair on device (watertight, floor removal, decimate to the triangle budget; the hub's `/v1/repair` only for meshes too big or broken for the device) → new iteration.
8. **Next**: Slice & print · Design something for it (scan-to-fit) · Save only.

### Turntable scan
Fixed camera on Alex's mount; AVFoundation with locked focus and exposure and fixed zoom; the app counts 24 shots per ring (one per 15° click), prompts 2–3 rings at different heights, then "lay it on its side" for the bottom. Saves to `captures/` with a `request.json` for the Mac helper. Scale: caliper value, or **scale transfer** from a quick guided LiDAR scan (Phase 4 stretch).

### Describe (design request)
Progressive form; only Tier 1 is required. **On device first (D-09):** Apple's on-device model picks a template and fills its parameters, and the geometry kernel builds the part immediately. If no template fits, the app offers the opt-in paths (Apple's Private Cloud Compute model, or Claude + OpenSCAD on the hub), which may ask up to ~3 clarifying questions and show a one-paragraph plan for approval.

**Tier 1: always**
| Field | Control | Why |
|---|---|---|
| What is it / what should it do? | Multiline text + dictation | Core intent |
| Category | Picker: holder/organizer · bracket/mount · enclosure/case · adapter/spacer · replacement part · hook/clip · sign/lettering · decorative/figurine · other | Pipeline + templates |
| Photos | `PhotosPicker` + camera, up to ~6; hint "include a ruler, coin, or calipers" | Context, scale |
| Overall size | L × W × H (mm/in), "approximate" toggle, or "must fit within…" | Envelope; bed check |

**Tier 2: functional categories**
Critical dimensions (rows: label · value · tolerance · kind) · fits onto / holds (text + link to a scan) · fit type (press/snug/loose → clearance from calibration) · fasteners (none · M2–M5 · wood screws · magnets · heat-set inserts · snap-fit · glue) · load (light/medium/heavy) · bed face / show face.

**Tier 3: optional**
Material · supports (avoid/allow) · max print time · split into parts allowed · environment (heat, outdoor, water; food contact → warning) · style (chamfer/fillet, text) · quantity · must-have · avoid.

**Helpers:** templates (box with lid, bracket, hook, cable clip, spacer, knob, bit holder, sign letter) · AR rough measure (envelopes only; calipers for fits) · on-device extraction with Foundation Models (draft field values from the description; user confirms).

**Result screen** (the Workspace's Design mode): 3D model, validation checklist (fits bed, overhang %, min wall, est. time/grams), and **parameter controls** generated from the template's schema (or the OpenSCAD Customizer schema for hub designs). Template parameters rebuild on device instantly; hub designs re-render via `/v1/render` (no LLM). "Ask for a change" → revision. "Slice" → Slice flow on device.

## Library tab
**Library (forge-ios#140, reworked as a file browser in forge-ios#211, plan [`library-browser.md`](../plans/done/library-browser.md); round 3 Flow 2, forge D-33, D-12 rev 6):** the person's folders as the Files app shows them, with thumbnails (`App/Sources/Projects/`, type names unchanged).
- **Browsing:** the root shows *Continue*, then each folder Library reads as a location (its place, *saving here* on the save location); with only one folder, its contents directly. A folder page shows its own folders, projects (thumbnail and a *Project* mark) and loose files, from the scanner's tree (`ProjectsStore.libraries`, `group(at:)`); pages push on the tab's `NavigationStack` (`LibraryStack`, `LibraryPage`). A page's title menu lists the folders above it, nearest first, then Library, to jump back (Files' path menu).
- **Title menu at the root** (`toolbarTitleMenu`): *Save new projects to* with a checkmark on the save location and every folder, *Add a Folder…*, *Show in Files*. After the folder picker one question: **Save Here** / **Only Show Its Projects**.
- **Toolbar:** Settings, ＋ (New Plate · Import a File · Add a Folder…; *Import a File* copies the files into a new project in the save location and opens its page, D-12) and the **View menu** (ellipsis): *View As* Icons · List · Columns (Columns at regular width only); *Sort By* Name · Date Modified · Date Added · Kind · Size; *Folders First*; **Show Everything Inside** (remembered per folder, off by default: that folder and everything under it as one grid, today's flattened Library); *Group by Project* while everything shows. Kept in the app's defaults (`library.*`).
- **Columns** (iPad, regular width): one column per folder; picking a folder or project opens the next column, picking a file shows its preview and facts with **Open** in the last one (`LibraryColumns`).
- **Search** (*Search this folder*, always visible) looks in the folder and below and matches project names, file names and capture descriptions. The kinds *All · Models · Prints · Captures* are a segmented control at the top of every folder (back from before #211, forge-ios#227), and while searching they're the search's scopes (`.searchScopes`); a kind other than All shows everything of that kind inside the folder. Results end with *Search all of Library* (below the root) and *Search everywhere for "…"*, which hands the query to Search (`AppRouter.searchQuery`). Search's *Your library* rows push a kind or a folder through `AppRouter.libraryFilter`.
- **A tap opens the file** (`LibraryOpener`): STL, 3MF and OBJ on the plate (downloaded from iCloud first, slices saved into its folder); G-code in the G-code viewer (`GCodeViewerView`, `GCodeFileView` while the rebuilt screens are off; read through the folder's security scope); USDZ captures in Quick Look (a temporary copy). Other files (STEP, SCAD, AMF, PLY) open Get Info. A folder opens its page. **A project that is one file** (one model or one G-code file, no captures: anything from Discover, an import, a made part) opens that file the same way, and its context menu adds *Show Project*; other projects open their page (forge-ios#227).
- **Get Info** from the context menu (Open · Print Again for G-code · Get Info · Show in Files), a swipe and ⓘ on list rows, and ⓘ on a project page: an `.inspector` (a sheet on compact widths) with the preview, Open, kind, size, dates, where it is, whether it's on this device, what the slicer wrote, a project's prints with **Print Again** and its captures (`LibraryInfoView`). Nothing renames, moves or deletes (D-12).
- **Cards:** a thumbnail from `QLThumbnailGenerator` (the app's thumbnail extension draws STL, 3MF, OBJ and G-code), drawn in the app the same way when Quick Look has nothing within 4 s, cached by file, modification date and size in memory and in *Caches/LibraryThumbnails*; iCloud placeholders are never downloaded for a thumbnail. A capture with no model is pictured by its first photo, filling the card. Folders show a folder and how many items they hold. Name and one line in words ("1 model · prints in 3h 12m", "Capture · 3 photos · 4 sizes"). Two columns on a phone (one at accessibility text sizes), three or more from medium width.
- **iPad sidebar:** *Library* with Models · Prints · Captures (each everything of that kind, flattened) and *Locations* with every folder Library reads; each row is its own `LibraryStack`.
- **Empty Library:** "Everything you have, in one place", *Find a Model* (Discover), *Import a File*, *Use a folder you already have*, and where new projects save.
- **Project page:** the model big, its file line and (with several folders) its folder; **Slice** opens it on the plate and saves slices into its iteration folder (a menu when there are several models); *Prints* from each G-code's `slice.json` and header, with **Print Again** (the selected printer through the preflight when it can start prints, D-17; Export otherwise); *Captures* from `captures/*/capture.json`; *Files*, every file by folder, each opening like a tap in a folder; *Show in Files*.
- Details (captures, slice records, the date added from `forge.json`) come from small JSON files on the device, read once per project change (`LibraryDetails`).

### Later
- "Organize" suggests iterations for old files; nothing moves until the person confirms (D-12).
- Project detail as an iteration timeline (v001, v002…) with thumbnails; per iteration: model, parameters, slices (profile, estimates, hardware snapshot), print records (outcome, photos, notes, rating).
- Actions: Duplicate & tweak · Compare iterations (parameters, estimates, photos) · Export (STL/3MF/G-code/SCAD; 3MF carries the provenance metadata, D-42) · View in AR at 1:1.
- Import Orca, Prusa and Bambu 3MF projects (plates, objects, modifiers, per-object settings) losslessly through the engine that wrote them, where SlicerKit supports it (D-42).

## Printer tab (by capability, D-39)
The tab asks the connection for capabilities, never for its connector: each section below appears only when its capability is there (temperatures need heaters in the snapshot and `TemperatureControlling` to edit them, job controls need `JobControlling`, the E-stop needs `EmergencyStopping`), down to export only, which is what the tab shows with no printer set up. *Send G-code* is always there: share it, save it to Files or an SD card in a USB-C reader (the Export connector), or upload it to a printer that takes files. The right-hand column is how the **Moonraker connector**, the richest, provides each one; OctoPrint maps its own API onto the same capabilities, and PrusaLink, Elegoo SDCP and Bambu LAN (Developer Mode, opt-in) will too. `Packages/PrinterKit/Sources/PrinterKit/*/README.md` maps each connector; more connectors: [forge-ios#23](https://github.com/h3ckman/forge-ios/issues/23).

**Printers** (Settings › Printers): several saved printers, each a `PrinterRecord`: machine (model, build volume; proposed from what the connection reports, e.g. Moonraker's axis limits), connection (connector, address; API keys in the Keychain by printer), and the hardware on it now (nozzle, nozzle material, loaded material, build plate). The tab's title menu switches printers, or to "No printer: export". Adding one lists the hosts Bonjour finds (Moonraker, OctoPrint, PrusaLink; PrusaLink shows as not supported yet) or takes an address by hand. When nothing turns up after a few seconds, *No printers found* explains that Moonraker announces itself only with a `[zeroconf]` section in `moonraker.conf`, links Moonraker's documentation and the *Turn on zeroconf* help page, and points to entering the address; the app never edits or tells people to edit a file it can't see ([#27](https://github.com/h3ckman/forge-ios/issues/27)). A saved key that changes reconnects. The single printer of earlier versions migrates on first launch, with its key.

**Upload and print** (D-17): with `FileUploading` and `JobControlling`, *Send G-code* offers *Upload and print…*, which opens the preflight sheet. It checks what the connection can (printer ready and idle, heaters off) and what the record says against the file's header (nozzle; material when known; the bed it was sliced for), asks the person to confirm the bed is clear (with the latest webcam frame when there's a camera) and the filament, and needs every warning ticked. Only its *Start print* button starts a print; the printer is checked again between upload and start. The sheet names the file and the printer (name and address) to check it's the right one. When it fails, `PrintStart` says whether the file reached the printer (`PrintStartError`: upload failed; uploaded but no longer ready; uploaded but the start refused), and the sheet says what to do next (`PrinterErrorText`): send again, fix the key in Settings › Printers, free space, or start the uploaded file from the printer. *Upload without starting* sends the file only. Checklist for the real printer: [`printing-on-a-real-printer.md`](../guides/printing-on-a-real-printer.md).

**Printer health** (forge D-50, [#36](https://github.com/h3ckman/forge-ios/issues/36)): with `LogReading` or `JobHistory`, the tab reads the job history and the end of `klippy.log` and `moonraker.log` when it connects and again when a job ends, and runs `PrinterDoctor`'s checks on the device. A health card says *Healthy*, *Worth a look* or *Needs attention* with the worst finding; *Details* lists each finding with what it means, the next step and *Show in the log*, plus the recent jobs and how each ended. After a cancelled or failed job a summary card tells the story ("Klipper stopped bracket.gcode after 3 h 41 min with “Extrude below minimum temp”. Just before, the hotend reading went from 197 °C to 170 °C in 1 s with the heater at full power…") and the next step. The preflight adds a *Printer health* warning to tick when the last job ended from a sensor fault, a heater keeps glitching or the controller link failed. The log viewer shows either log, filtered by level (Stats lines hidden by default), searchable, opened at a finding's lines. A real `klippy.log` runs to tens of megabytes and the doctor reads its last 8 MB, so the viewer (`LogBrowser`, [#104](https://github.com/h3ckman/forge-ios/issues/104)) filters and searches off the main actor with progress and *Stop*, and lists a page of lines around the evidence (*Show earlier lines*, *Show later lines*). *Read earlier lines from the printer* fetches the megabyte before by byte range (`LogReading.readLog(_:bytes:)`); the menu shares the lines read as a `.log` file or opens the whole file in the browser where the host serves it (Moonraker's `/server/files/logs/…`). Try it on the simulator with `-doctor.previewKlippyMB 80` (Debug builds): the doctor's preview printer with an 80 MB log. Read only: nothing here changes the printer. AI explanations plug in through `LogInterpreting` (D-51), not built; whether they're free or paid is open.

| Section | Contents | Moonraker connector |
|---|---|---|
| Status card | State, file, progress, ETA, layer, Z, temps (actual/target) with sparkline | `printer.objects.subscribe`: `print_stats`, `display_status`, `virtual_sdcard`, `toolhead`, `extruder`, `heater_bed` `exclude_object`; layers need the slicer's `SET_PRINT_STATS_INFO`; ETA is computed in the app (Moonraker sends none); sparklines from `server.temperature_store` |
| Webcam | Live view, fullscreen, snapshot to print record | `server.webcams.list` → stream/snapshot URLs |
| Job controls | Pause · resume · cancel (confirm) · emergency stop (guarded) · exclude an object | `printer.print.*`, `printer.emergency_stop`, `EXCLUDE_OBJECT` |
| Tune (live) | Speed % (`M220`), flow % (`M221`), fan, temps, Z adjust (`SET_GCODE_OFFSET Z_ADJUST=`), pressure advance | `printer.gcode.script` |
| Motion | Home, jog (0.1/1/10 mm), motors off, extrude/retract (hot only) | `printer.gcode.script` |
| Macros | Buttons for `gcode_macro` objects (grouped, favorites) | object list + `printer.gcode.script` |
| Presets | Preheat PLA+/PETG/TPU, cooldown | gcode script |
| Files | G-code files with thumbnails; upload; delete; print (preflight); job queue | `server.files.*`, `/server/files/upload`, `server.job_queue.*`; thumbnails and the slicer's estimates from `server.files.metadata` |
| History | Past prints, durations, outcomes | `server.history.list` (optional Moonraker components: check `server.info` `components` and hide what's missing, D-36) |
| Console | Send G-code; responses | `notify_gcode_response` |
| Hardware | Current snapshot + change log (nozzle swaps, etc.) | App (`_printer/` in the projects folder) |
| Calibration | Clearance, flow, PA, temp results per material | App (`_printer/` in the projects folder) |
| Connection | Connector, LAN / Tailscale / offline; firmware and host versions | `server.info`, `printer.info` |
| Advanced | "Open Fluidd" (or the printer's own web UI) in an in-app browser (config, updates, logs) (D-16) | Web UI |

## System surfaces
Built so far, and the push seam for later: [`system-surfaces.md`](system-surfaces.md) ([#46](https://github.com/h3ckman/forge-ios/issues/46)).
- **Live Activity** (ActivityKit + the `ForgeWidgets` extension, views in `LiveActivityShared`). Attributes: printer, file. Content state: phase, progress, end time, layer/total, nozzle, bed, message (`spec/print-activity-state.schema.json`). Started and updated locally while the app follows the printer; push-to-start and updates from the hub later (forge D-13, opt-in); ends with a final state.
- **Notifications** (built): finished, stopped (with the printer doctor's finding), cancelled, paused, first layer done; each switchable. Later: filament runout as its own kind, macro-triggered alerts, "Mac finished your scan"; actions View and Pause.
- **App Intents** (built): time left, printer status, pause and resume with confirmation, slice a file, printer and project entities in Spotlight. Later: "Preheat for PLA+", "Reprint last" (both with confirmation, D-17), **Widgets** (status), a **Control Center** control (pause/resume).

## Packages
Every package, its kind and its license: [`Packages/README.md`](../../Packages/README.md). Boundaries and the dependency graph: `../forge/docs/architecture.md` › *Package boundaries*. From outside, at published versions (D-31): **SlicerKit** (`SlicingEngine`, `SlicingSession`, common settings, the settings schema; `GCodeKit` and `GCodeKitUI`; MPL-2.0) and the engine packages `SlicerKitOrca` (and `SlicerKitPrusa` after G2), each a prebuilt binary under **AGPL-3.0**. Only the app target imports the engine packages; the app slices through its `PlateSlicing` seam, which tests fake.

## Frameworks
SwiftUI · Observation · SwiftData (index) · Swift Concurrency · URLSession + `URLSessionWebSocketTask` · Network · RealityKit (Object Capture, `PhotogrammetrySession`; SceneKit is soft-deprecated) · Sampo3D (the camera, input and wgpu renderer of every 3D view, forge D-52, D-56) · ModelIO · ARKit · PhotosUI · AVFoundation (turntable) · ActivityKit · WidgetKit · App Intents · UserNotifications · BackgroundTasks (continued processing) · MetricKit · Security (Keychain) · LocalAuthentication · FoundationModels (on-device model; Private Cloud Compute opt-in) · swift-openapi-generator runtime. Third-party: Manifold (geometry kernel, Apache-2.0).

## Platform details that bite
- **Slicer engines on device:** each engine package is a large prebuilt binary (libslic3r + Boost, TBB, CGAL…); two engines roughly double the app's engine size (measured in spike S12). SlicerKit runs the engine off the main actor, estimates memory before big plates, and cancels cleanly under memory pressure; Forge slices with one engine at a time, adds the increased-memory-limit entitlement (enabled per App ID; only some devices get more), lowers the thread cap when the device runs hot, and releases buffers before Object Capture reconstruction. Limits: SlicerKit's `docs/on-device.md`.
- **Device floor (D-26):** full features on A17 Pro / M1 and later; below that, design help is unavailable (no Apple Intelligence) and big plates may not fit.
- **iPad windows:** freely resizable since iPadOS 26, with a menu bar; layouts follow Apple's size class for structure and our layout classes for density, never the device idiom ([`conventions/ui.md`](../conventions/ui.md) rule 3).
- **AGPL:** license notices and a source link in Settings › Licenses, corresponding source for every release tag (D-14). TestFlight and the App Store: what we do and the residual risk are in [`store/compliance.md`](../store/compliance.md) (D-38, D-43); Alex confirms before the first store submission.
- **Storage:** iCloud container (`iCloud.app.thingforge`, `FORGE_ICLOUD_CONTAINER` in `Config/Base.xcconfig`) with public document scope (`NSUbiquitousContainers`; files under the container's `Documents/`) so the folder shows in Finder; call `url(forUbiquityContainerIdentifier:)` off the main thread; fall back to local Documents (`UIFileSharingEnabled` + `LSSupportsOpeningDocumentsInPlace` keep it visible in Files); a chosen folder comes from the folder picker and is kept as a security-scoped bookmark. Use `NSFileCoordinator` for writes, `NSMetadataQuery` for changes, and download evicted files before reading. The iCloud capability needs the paid Developer Program.
- **Local Network privacy:** `NSLocalNetworkUsageDescription`, plus `NSBonjourServices` for the services discovery browses (Moonraker, OctoPrint, PrusaLink; D-39).
- **ATS:** allow local networking for LAN HTTP; HTTPS (`tailscale serve`) for Tailscale hostnames.
- **Background:** don't rely on background sockets; Live Activities and alerts arrive via APNs from the hub.
- **Units:** USDZ meters/Y-up → mm/Z-up at the boundary; `MDLAsset.canExportFileExtension("stl")` check before export (spike S2).

## UX principles
- One primary action per screen; destructive actions confirm; remote starts always show the preflight sheet.
- Show where numbers come from ("est. by OrcaSlicer 2.5.3 · 0.12 Detail PLA+").
- Every screen works at every layout class (compact, medium, expanded, large, and compact height); resizing never loses state.
- The UI says *slicer*, never *engine* or *driver*.
- Long jobs (slice, reconstruct, design) show progress plus "what's happening" text and can be cancelled.
- Accessibility: Dynamic Type, VoiceOver labels, haptics on state changes.

## Testing
The rules: [`conventions/testing.md`](../conventions/testing.md). Snapshots, how: [`ui/snapshot-tests.md`](../ui/snapshot-tests.md).
