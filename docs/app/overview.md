# The app

_Target: iOS 27 on iPhone 18 Pro and iPad (designed together, D-25), Xcode 27, Swift 6. Status: current ([forge-ios#415](https://github.com/h3ckman/forge-ios/issues/415), [forge-ios#428](https://github.com/h3ckman/forge-ios/issues/428)); each section says what's built, and "Not built yet" lines name what isn't. Updated: 2026-12-23. Adaptive layouts: `../forge/docs/ui-design.md`; what later platforms share: `../forge/docs/platforms.md`._

## Name and identifiers (forge D-58)
People see **Thingforge**: the Home Screen name, permission prompts, Siri and Shortcuts (`.applicationName`), the share sheet, widgets and help. The repo, modules, targets, schemes, folders and the `forge://` URL scheme keep the name Forge from before the rename; people never see it. Every identifier is built from `FORGE_BUNDLE_PREFIX = app.thingforge` in `Config/Base.xcconfig`: the app is `app.thingforge`; its extensions `app.thingforge.widgets` (widgets and the Live Activity), `.share`, `.preview` and `.thumbnail`; the app group `group.app.thingforge`; the iCloud container `iCloud.app.thingforge`. Keychain items use the app's default access group. Only the paid developer account registers these: every other team, a free Personal Team included, sets its own prefix in the gitignored `Signing.local.xcconfig`, which `Base.xcconfig` includes last so it wins.

## Navigation
Tabs, Settings, the current-print accessory, Discover's screens and the `forge://` links: [`app/navigation.md`](navigation.md).

## Public beta (TestFlight) bar (D-43)
Much smaller than 1.0, and it comes right after G1: import STL/3MF/OBJ → place, orient and scale → slice on the device with Orca → layer preview → send through **Moonraker or OctoPrint**, or **export** (D-39 tiers 0–1) → the Printer tab → projects with slice records. Discover beyond links, scanning, model creation, the hub and PrusaSlicer come in later betas. Tracked as the [Public beta (TestFlight)](https://github.com/h3ckman/forge-ios/milestone/3) milestone. Before the first public post: the name, the Apple Developer Program, the launch kit, and `CONTRIBUTING.md` (forge D-43); the AGPL and App Store position is in [`store/compliance.md`](../store/compliance.md).

## First run: pick what you want (D-36)
Nothing is required up front. The first screen is one welcome (`WelcomeScreenView`; forge D-49): what Thingforge does (Discover, Create, Slice and print), the privacy line with Learn More, **Continue**, and **Try the Demo Printer**, which turns on demo mode. Then Discover. Each setup step comes up the first time a feature needs it, and each can be skipped and done later from Settings:

1. **Printer tab, empty:** Choose G-code…, Set Up a Printer, Learn More, Try Demo Mode.
2. **Add Printer** (D-39): it searches at once (*On This Network*: Bonjour for Moonraker and OctoPrint; PrusaLink is listed as not supported); *No Printers Found* explains zeroconf; *Enter an Address* takes one by hand.
3. **The connection form:** name, color, Connector (Klipper (Moonraker) or OctoPrint), Address, OctoPrint's API key (*Request a Key from OctoPrint*; kept in the Keychain), Test Connection, Machine (model and build volume) and *On the Printer Now* (nozzle, nozzle material, loaded material, build plate).
4. **Print settings:** the plate's inspector picks the printer, printer profile, process and filament; with no printer, slicing ends in Export.
5. **Storage:** nothing to choose. New projects save on the device (*On My iPhone › Thingforge*); the first save offers iCloud Drive (*Use iCloud Drive* / *Keep on This Device*); folders are added from Library and read in place, nothing moved (forge D-12 rev 6).
6. **Notifications:** a primer asks after the first print starts.

Not built yet: a printer-model catalog, Moonraker logins, an away-from-home address (Tailscale), QR codes, pairing the hub, and a calibration coupon for the default fit.


## Create tab
Opens to **Create's home** (built, [`create.md`](../features/create.md); Settings › Create › *Open Create on the Camera* opens the camera instead):
- **The camera card**, *Measure or Scan with the Camera*: *Measure a Part* and *Scan an Object*.
- **Generators** ("Parts made from a few settings"): *Describe It* (AI), *Make a Part* (the typing page), then Sampo3D's generators: Name Keychain, Name Plate, Spacer, Round Holder, Box with Lid, Block, Basic Shape. A generator opens its editor full screen: a Size row, the settings from its manifest with findings under each, and *Make*, which saves a project (`v1/<name>.stl` and `generator.json`) and opens it on a new plate.
- **Start From:** New Plate, Import a Model (Test Cube in their menus).
- **Continue:** the draft and up to three plates in progress.

Parts are built on the device by Sampo3D's geometry core.

### The camera and the typing page
- **The camera** has two goals, Part and Scan. A part takes Measure (LiDAR, with its ±), Enter a Size, Guide Me ("A few questions"), Photos, Walk Around (Object Capture) and Import, then *Make It* or *Save Draft*. *More* holds Details, Guide Me and the AI choice (Off, Help, Lead).
- **The typing page:** a description, *Make It As* (Spacer, Round Holder, Box with Lid, Block), *Dimensions That Matter* with a badge for each value's source, *Suggest Values* (AI), Photos; then *Make It* or *Save Draft*.
- **Every dimension shows its source:** typed, LiDAR, scan, or AI-inferred (naming the provider). *Save Draft* writes a new project in Library without a model, and *Continue* on its page opens it here again; a capture's facts go in `captures/<timestamp>/capture.json`.

### Scan (guided Object Capture)
*Scan an Object*, or *Walk Around* in the camera, runs a guided Object Capture (`ObjectCaptureFlow`, CaptureKit). The device reconstructs at `.reduced`, the only level iPhone and iPad offer (`Reconstruction`); scans save into a project and show under Library's *Scans*. Quality and the paths for more detail: `../forge/docs/scanning.md`.

### Import a file
Two ways in, for STL, 3MF, OBJ and G-code ([`files-and-ar.md`](files-and-ar.md)); SCAD isn't taken yet, and Library lists a SCAD file without opening it:
- **Save to Thingforge** (the share extension, which also takes USDZ, links to such files and model pages) saves into a new or existing project in Library and opens nothing.
- **Thingforge's icon** in the share sheet of Files, Mail or AirDrop opens the file in place, copying nothing: a model on a new plate, G-code in the G-code viewer.

### The plate: slice and print
Every model opens on the plate, a full-screen cover (built, [`plate.md`](../features/plate.md)):
1. **Place:** Sampo3D's wgpu view of the bed and build volume; a glass tool palette with Move, Rotate, Scale, Lay on Face and Snapping; Home, Fit All and the View menu; ＋ adds From Library…, Import a Model… or the Test Cube; Undo and Redo. The overflow menu holds Arrange All, View in AR and Help.
2. **Print Settings** (the inspector): Printer, Printer Profile, Process, and Filament filtered to the printer profile; Layer Height, Infill, and Supports (Off, Normal, Tree). The slicer is OrcaSlicer or PrusaSlicer (a beta), with a menu when both know the printer.
3. **Slice:** *Prepare · Preview* switches views; *Slice* checks memory first for big plates (SlicerKit's `estimate()`), shows progress, and can be cancelled (*Cancel Slice*). Leaving the app keeps it going (`BGContinuedProcessingTask`).
4. **Preview:** the layers in SlicerKit's G-code preview, with its own camera and gestures.
5. **Hand-off:** *Print…* (→ Before Printing, D-17), *Upload Only*, or *Export G-code* (*Share…*, *Save to Files or SD Card…*). With no printer it is *Export…*.
6. **Records:** each slice is saved beside the model in `slices/<when>_<engine>…/` with `slice.json` and `hardware.md` (`SliceRecord`). Every object is labeled for Klipper's exclude_object.

Closing an unsaved plate asks *Save this plate?* (Save Plate, Discard, Cancel); a saved one becomes a **plate in progress**, kept in Application Support (`KeptPlates`) and shown under Continue in Library and Create.

Not built yet: all of a slicer's settings, comparing slices, 3MF provenance metadata (D-42), scenes and the printed look on the plate, the Mac helper for detailed scans, the turntable, a scale check, the old design request's forms and templates, a Notes field, reading a caliper, Check Fit in AR, reopening a generator run, and presets.

## Library tab
**Library** (built; `App/Sources/Library/`, reading folders through `ProjectsStore` in `App/Sources/Projects/`; forge D-33, D-12 rev 6): the person's folders as the Files app shows them, with thumbnails.
- **What it reads:** a project is a folder with `forge.json`, or with models or G-code; a group is a folder of projects. Folders are read as Library goes, again on launch and on return; there's no database or index. Library never moves, renames or deletes a file (D-12). Spotlight indexes projects.
- **The root:** *Continue* (plates in progress; *See All* lists them as *Plates in Progress*), then each folder Library reads as a location ("Saving here" on the save location). A folder page shows its folders, projects and loose files.
- **Kinds:** All, Models, G-code, Scans, as chips and as the search's scopes.
- **Title menu:** *Save New Projects To*, the folders, *Add a Folder…*, *Show in Files*. Adding a folder asks *Save Here* or *Only Show Its Projects*.
- **Toolbar:** Settings; ＋ (New Plate, Import a Model, Add a Folder…, Find a Model); *Sort & View*: Show As Icons, List or Columns (Columns at regular width); Sort By Name, Date Modified, Date Added, Kind or Size; Folders First; Show Everything Inside; Group by Project.
- **Search:** *Search This Folder* (or *Search Library* at the root) looks in the folder and below; results end with *Search All of Library* and *Search Everywhere*, which hands the query to Search.
- **A tap:** a folder opens its page; a project opens its page, or its one viewable file; a model opens its model page; G-code opens the G-code viewer; anything else opens Get Info.
- **A long press:** View in 3D, Print…, Share, then Get Info, Show in Files (and Show Project). *Select* offers Share and Show in Files.
- **Project page:** the cover with View in 3D, the name, one *Print…* (a menu when there are several models), or *Continue* for a saved draft, which opens it in Create; G-code rows, each with *Print…*; Scans; Files; Show in Files; Get Info. Print records show the printer, the date sliced, the time and the grams.
- **Cards:** thumbnails from `QLThumbnailGenerator` (the app's thumbnail extension draws STL, 3MF, OBJ and G-code), cached in *Caches/LibraryThumbnails*; iCloud placeholders are never downloaded for a thumbnail.
- **iPad sidebar:** Library with Models, G-code and Scans (the code's `LibraryFilter` still says `.prints` and `.captures`), and *Locations* with every folder.
- **Empty Library:** "Everything You Make, in One Place", *Find a Model*, *Import a Model*, *Use a Folder You Already Have*, and where new projects save.
- **Saving:** the first save offers iCloud Drive (*Use iCloud Drive* / *Keep on This Device*).

Not built yet: rename, move or delete; Collections; versions and iteration timelines in the UI; "How did it go?" and photos of prints; Print Again; plates that save themselves; Recent; "Untitled plate"; organizing old files into iterations (D-12); importing Orca, Prusa and Bambu 3MF projects losslessly (D-42).

## Printer tab (by capability, D-39)
The tab asks the connection for capabilities, never for its connector: each part below appears only when its capability is there (temperatures need heaters in the snapshot and `TemperatureControlling` to edit them, job controls need `JobControlling`, the Emergency Stop needs `EmergencyStopping`), down to export only, which is what the tab shows with no printer set up. Thingforge talks to **Klipper (Moonraker)** and **OctoPrint**; `Packages/PrinterKit/Sources/PrinterKit/*/README.md` maps each connector; more connectors: [forge-ios#23](https://github.com/h3ckman/forge-ios/issues/23).

**Printers** (Settings › Printers and Notifications, or the tab's title menu): several saved printers, each a `PrinterRecord`: machine (model and build volume), connection (connector, address; OctoPrint's API key in the Keychain), and what's on the printer now (nozzle, nozzle material, loaded material, build plate). A swipe forgets one; *In the Printer Tab* picks the one the tab shows. The tab's title menu switches printers, or to *No Printer (Export Only)*. Adding a printer searches at once and lists the hosts Bonjour finds (Moonraker, OctoPrint; PrusaLink shows as not supported). When nothing turns up, *No Printers Found* explains that Moonraker announces itself only with a `[zeroconf]` section in `moonraker.conf`, links the *Turn on zeroconf* help page, and points to *Enter an Address*; the app never edits or tells people to edit a file it can't see ([#27](https://github.com/h3ckman/forge-ios/issues/27)).

**The dashboard:**
- **Status:** state, file, progress, time left, heaters, fan and speed, with Pause or Resume, Stop Print, and Restart Firmware or Restart Host when Klipper needs it (Moonraker: `printer.objects.subscribe`, `printer.print.*`). A tap on a heater sets its target, with presets.
- **Send G-code:** *Upload and Print…*, *Send to Printer* (upload without starting), *Save to Files or SD Card…*, *Share*. With no printer, this is all the tab offers: *Choose G-code…*, *Set Up a Printer*, *Learn More*, *Try Demo Mode*.
- **Temperatures, the camera** (Moonraker: `server.webcams.list`), **Printer Health**, the **last job**, and **Emergency Stop** (`printer.emergency_stop`, never a queued `M112`).

**Before Printing** (D-17): *Upload and Print…* (or the plate's *Print…*) opens the checks: the file, the printer it was made for if that's known, the printer it goes to, then Printer Ready, Heaters Off, Bed Clear, Filament Loaded, Nozzle, Material, Bed Size and Printer Health, compared with the file's header; every warning must be ticked. Only *Start Print* starts a print, and the printer is checked again between upload and start. When it fails, `PrintStart` says whether the file reached the printer (`PrintStartError`), and the sheet says what to do next (`PrinterErrorText`). Checklist for the real printer: [`printing-on-a-real-printer.md`](../guides/printing-on-a-real-printer.md).

**Printer Health** (forge D-50, [#36](https://github.com/h3ckman/forge-ios/issues/36)): with `LogReading` or `JobHistory`, the tab reads the job history and the end of `klippy.log` and `moonraker.log` when it connects and when a job ends, and runs `PrinterDoctor`'s checks on the device. The card says *Healthy*, *Worth a look* or *Needs attention* with the worst finding; its page lists Findings (what each means, the next step, *Show in the Log*), Recent Jobs and Logs, with *Check Again*. Before Printing adds a Printer Health check when the last job ended from a sensor fault, a heater keeps glitching or the controller link failed. The log viewer (`LogBrowser`, [#104](https://github.com/h3ckman/forge-ios/issues/104)) filters and searches the last 8 MB off the main actor, pages around the evidence, and can fetch the megabyte before (`LogReading.readLog(_:bytes:)`). Try it on the simulator with `-doctor.previewKlippyMB 80` (Debug builds). Read only: nothing here changes the printer. AI explanations plug in through `LogInterpreting` (D-51), not built.

Not built yet: tune (speed, flow, Z adjust, pressure advance), motion and jogging, macros, the printer's file list and job queue, a console, a hardware change log, calibration results, opening Fluidd in the app, printer groups, connectors beyond Moonraker and OctoPrint (PrusaLink, Elegoo SDCP, Bambu LAN), Moonraker logins, an away-from-home address (Tailscale), Obico, and security checks.

## System surfaces
Built so far, and the push seam for later: [`system-surfaces.md`](system-surfaces.md) ([#46](https://github.com/h3ckman/forge-ios/issues/46)).
- **Live Activity** (ActivityKit + the `ForgeWidgets` extension, views in `LiveActivityShared`). Attributes: printer, file. Content state: phase, progress, end time, layer/total, nozzle, bed, message (`spec/print-activity-state.schema.json`). Started and updated locally while the app follows the printer; push-to-start and updates from the hub later (forge D-13, opt-in); ends with a final state.
- **Notifications** (built): Print finished, Print stopped by an error (with the printer doctor's finding), Print cancelled, Print paused, First layer done, Ready to Print; each switchable. Later: filament runout as its own kind, macro-triggered alerts, "Mac finished your scan"; actions View and Pause.
- **App Intents** (built, `App/Sources/Intents/PrinterIntents.swift`): Time Left, Printer Status, Pause and Resume with confirmation, Slice a File, Open the Camera; printer and project entities in Spotlight. Later: "Preheat for PLA+", "Reprint last" (both with confirmation, D-17), **Widgets** (status), a **Control Center** control (pause/resume).

## Packages
Every package, its kind and its license: [`Packages/README.md`](../../Packages/README.md). Boundaries and the dependency graph: `../forge/docs/architecture.md` › *Package boundaries*. From outside, at published versions (D-31): **SlicerKit** (`SlicingEngine`, `SlicingSession`, common settings, the settings schema; `GCodeKit` and `GCodeKitUI`; MPL-2.0) and the engine packages `SlicerKitOrca` (and `SlicerKitPrusa` after G2), each a prebuilt binary under **AGPL-3.0**. Only the app target imports the engine packages; the app slices through its `PlateSlicing` seam, which tests fake.

## Frameworks
SwiftUI · Observation · Swift Concurrency · URLSession + `URLSessionWebSocketTask` · Network · RealityKit (Object Capture only: CaptureKit and Create's `ObjectCaptureFlow`, with `PhotogrammetrySession`) · Sampo3D (the camera, input and wgpu renderer of every 3D view, its readers and its geometry core, which builds Create's parts; forge D-52, D-56) · ARKit (LiDAR measuring) · PhotosUI · AVFoundation (the camera) · Quick Look (AR Quick Look) · Core Spotlight · ActivityKit · WidgetKit · App Intents · UserNotifications · BackgroundTasks (continued processing) · MetricKit · Security (Keychain) · FoundationModels (on-device model). Library keeps no database: it reads the folders.

## Platform details that bite
- **Slicer engines on device:** each engine package is a large prebuilt binary (libslic3r + Boost, TBB, CGAL…); two engines roughly double the app's engine size (measured in spike S12). SlicerKit runs the engine off the main actor, estimates memory before big plates, and cancels cleanly under memory pressure; Thingforge slices with one engine at a time, adds the increased-memory-limit entitlement (enabled per App ID; only some devices get more), lowers the thread cap when the device runs hot, and releases buffers before Object Capture reconstruction. Limits: SlicerKit's `docs/on-device.md`.
- **Device floor (D-26):** full features on A17 Pro / M1 and later; below that, design help is unavailable (no Apple Intelligence) and big plates may not fit.
- **iPad windows:** freely resizable since iPadOS 26, with a menu bar; layouts follow Apple's size class for structure and our layout classes for density, never the device idiom ([`conventions/ui.md`](../conventions/ui.md) rule 3).
- **AGPL:** every license's text in Settings › Licenses, built from [`third-party.json`](../../third-party.json) and the notices SlicerKit and Sampo3D carry; Settings › Source Code opens the build's tag; corresponding source for every release tag (D-14). TestFlight and the App Store: what we do and the residual risk are in [`store/compliance.md`](../store/compliance.md) (D-38, D-43); Alex confirms before the first store submission.
- **Storage:** iCloud container (`iCloud.app.thingforge`, `FORGE_ICLOUD_CONTAINER` in `Config/Base.xcconfig`) with public document scope (`NSUbiquitousContainers`; files under the container's `Documents/`) so the folder shows in Finder; call `url(forUbiquityContainerIdentifier:)` off the main thread; fall back to local Documents (`UIFileSharingEnabled` + `LSSupportsOpeningDocumentsInPlace` keep it visible in Files); a chosen folder comes from the folder picker and is kept as a security-scoped bookmark. Use `NSFileCoordinator` for writes, `NSMetadataQuery` for changes, and download evicted files before reading. The iCloud capability needs the paid Developer Program.
- **Local Network privacy:** `NSLocalNetworkUsageDescription`, plus `NSBonjourServices` for the services discovery browses (Moonraker, OctoPrint, PrusaLink; D-39).
- **ATS:** allow local networking for LAN HTTP; HTTPS (`tailscale serve`) for Tailscale hostnames.
- **Background:** don't rely on background sockets; Live Activities and alerts arrive via APNs from the hub.
- **Units:** Object Capture's USDZ is meters and Y-up; it becomes millimeters and Z-up at the boundary (D-15), and AR goes back the other way ([`files-and-ar.md`](files-and-ar.md#ar)).

## UX principles
- One primary action per screen; destructive actions confirm; remote starts always go through Before Printing.
- Show where numbers come from ("est. by OrcaSlicer 2.5.3 · 0.12 Detail PLA+").
- Every screen works at every layout class (compact, medium, expanded, large, and compact height); resizing never loses state.
- The UI says *slicer*, never *engine* or *driver*.
- Long jobs (slice, reconstruct, design) show progress plus "what's happening" text and can be cancelled.
- Accessibility: Dynamic Type, VoiceOver labels, haptics on state changes.

## Testing
The rules: [`conventions/testing.md`](../conventions/testing.md). Snapshots, how: [`ui/snapshot-tests.md`](../ui/snapshot-tests.md).
