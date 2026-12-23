# System surfaces: notifications, the Live Activity, App Intents

**Status:** built ([h3ckman/forge-ios#46](https://github.com/h3ckman/forge-ios/issues/46)), rebuilt on the kit ([h3ckman/forge#212](https://github.com/h3ckman/forge/issues/212), [h3ckman/forge-ios#415](https://github.com/h3ckman/forge-ios/issues/415)) · **Updated:** 2026-12-22

Where Thingforge shows up outside its own screens while a print runs, from forge's [`research/apple-frameworks.md`](https://github.com/h3ckman/forge/blob/main/docs/research/apple-frameworks.md). Everything here is local: the app follows the printer over its own connection while it runs or was just in use. With the app closed, iOS suspends it, so remote updates need a push sender on the hub or a relay (forge D-13), opt-in (D-24). The seam for that is in; the sender isn't.

## How it fits together
- **One printer connection for the app.** `AppServices.shared.printer` is the Printer tab's `PrinterStore`, connected to the selected printer at launch whichever tab shows. Sheets (the slice hand-off) and intents for another printer open their own short-lived connections; those drive no surfaces.
- **`PrintEventDetector`** (PrinterKit, portable) turns consecutive snapshots into events: started, first layer done (layer 2 begins), paused, resumed, finished, cancelled, failed. The first snapshot is only a baseline, so joining mid-print reports nothing old; a snapshot without a job (link down) isn't an end. The hub and Android can run the same rules.
- **`PrintMonitor`** feeds the detector and the Live Activity from every snapshot. A failed or cancelled print waits up to 20 s for the printer doctor's checks after the end (forge D-50), and uses its story and next step as the notification body and the activity's last message.

## The print in the tab bar (in the app)
Inside the app the print shows in the tab bar's bottom accessory (`App/Sources/Shell/ShellAccessoryView.swift`, `App/Sources/System/PrintStatusAccessoryView.swift`), as Music's mini player does: the printer's symbol in a progress ring, its name, how far along and the time left, and Pause or Resume when the connector has `JobControlling`. It reads the same `PrinterStore` as the Live Activity. A tap opens Printer. Beside the minimized tab bar it keeps the symbol and the percent. It shows only while the selected printer has a job, hides on Printer itself, and hides while a screen applies `.hidesPrintBar()`; the rules are `PrintBarVisibility`, tested with the demo printer printing and idle. In demo mode the accessory also holds the Demo capsule and Exit. Layout: [`app/navigation.md`](navigation.md).

## Notifications
- Kinds: Print finished, Print stopped by an error, Print cancelled, Print paused, First layer done, and Ready to Print (the nozzle and bed reached the temperatures they were asked for; `ReadyToPrintDetector`). Each is a switch in Settings › Notifications (on by default; `notifications.print.<kind>` in the app's defaults).
- Stopped, paused and first layer are **time sensitive** (`com.apple.developer.usernotifications.time-sensitive` in `App/Forge.entitlements`); finished, cancelled and Ready to Print are active.
- **Asking:** never at launch. The first time a print starts from Before Printing, the sheet shows the notification primer in place (*Know When a Print Is Done*, `NotificationPrimerView`): Turn On Notifications lets iOS ask; Not Now leaves iOS unasked. It shows once, and only while iOS has never asked (`NotificationPrimer`). Settings › Notifications offers Allow Notifications too, or opens iOS Settings when they're off.
- Shown while Thingforge is open as well; tapping one opens the Printer tab (`forge://printer`).

## The Live Activity
- `Packages/LiveActivityShared` (AGPL, Apple-only): `PrintActivityAttributes` (printer name and file; the printer's `look`, its identity color and symbol; `usesKitLook`) with `PrintActivityState` as the content state, the widget (`PrintActivityWidget`: Lock Screen, Dynamic Island compact, minimal and expanded) and its previews for every presentation and state. Colors are the printer-state tokens (`Tokens.Color.Printer`), the Printer tab's status dot.
- **The kit's design** (its record: [`ui/screens.md`](../ui/screens.md)). Attributes can't change while an activity runs, so the controller fixes the printer's look (`PrinterRecord.touch`) and sets `usesKitLook` when it starts one. The Lock Screen names the printer with its `IdentityBadge` and the phase as a capsule (symbol and words), then the file and the countdown, the bar in the phase's color, the percent, layer and end time, and the message, the heaters or, once stale, "Not up to date"; the island's compact and minimal views lead with a progress ring in the printer's color around the phase's symbol, and its key line takes the printer's color. Nothing in it moves on its own.
- **Units:** the widget extension has no app group, so it can't read the person's units: the activity's temperatures stay in °C, as the payload carries them. Siri's cards, drawn by the app, use the person's units.
- `Extensions/ForgeWidgets` is the widget extension, a one-line `WidgetBundle`.
- `PrintActivityController` starts the activity when a job is active and the app is connected, updates it only on a noticeable change (phase, layer, message, a percent of progress, a degree, a minute of end time), shows "Not connected" when the link drops, and ends it with the final state, kept on the Lock Screen for an hour. The countdown runs on the device between updates; an activity goes stale 15 minutes after its expected end with no word. An activity still running after a relaunch is adopted, not doubled. ActivityKit sits behind `PrintActivityHost`, so the logic is tested with a recorder.

### Remote updates, later (the seam)
- `PrintActivityController.relay` takes an `any PrintActivityPushRelay`. With one set, activities are requested with `pushType: .token`; the relay receives each activity's **update token** (with its printer and file) and the app's **push-to-start token** as they change. Nothing implements it yet; it would come with the hub's notification service and its opt-in setting.
- The push payload is `PrintActivityState` JSON as `aps.content-state`: [`spec/print-activity-state.schema.json`](../../spec/print-activity-state.schema.json), example in `spec/examples/`. Times are Unix seconds (not Apple's 2001 reference dates), so a sender in any language writes plain numbers. Final phases go with `"event": "end"`; push-to-start adds `"event": "start"`, `"attributes-type": "PrintActivityAttributes"` and `"attributes": {"info": {"printerName": …, "file": …}}`, optionally with `"look"` and `"usesKitLook"` beside `info` (the schema's `$defs/attributes`; example `spec/examples/print-activity-attributes.json`).
- Remote pushes also need the `aps-environment` entitlement and an APNs key on the sender's side (forge D-13; a paid developer membership). Not added yet.

## App Intents (forge D-51)
| Intent | Phrase (with the app's name, "Thingforge") | What it does |
|---|---|---|
| `PrintTimeLeftIntent` | "How long is left on my print" | Says the time left and the end time, marked "about" when estimated from progress |
| `PrinterStatusIntent` | "What's my printer doing" | State, progress, time left, nozzle and bed |
| `PausePrintIntent` | "Pause my print" | Asks to confirm, then pauses (`JobControlling` only) |
| `ResumePrintIntent` | "Resume my print" | Asks to confirm, every time: the printer moves again (D-17) |
| `SliceFileIntent` | "Slice a file" | Opens Thingforge with the picked model on a new plate; slicing and printing stay with the person |
| `OpenCameraIntent` | "Open the camera", "Measure a part" | Opens Create's camera on Part, for the Action button and Shortcuts |
| `OpenPrinterIntent`, `OpenProjectIntent` | (Spotlight, Shortcuts) | Show a printer or a project |

- **Snippets:** Printer Status and Time Left show the kit's `PrintStatusSnippet` (the printer's color and symbol, progress, the time left, the heaters on the heat scale in the person's units; none for an export-only printer); Pause and Resume show a `ConfirmationSnippet` under Siri's question, and when the print can't be paused or resumed (already paused, already printing, nothing printing, a connector that can't) they answer with a `SnippetMessage` instead of failing. Connection errors still fail the intent, so a shortcut stops on them (`PrinterSnippets`, `PrinterSnippetView`). Still to check with Siri on a device.
- No intent starts a print or moves the printer on its own (D-17). Each printer intent takes an optional printer; the selected one otherwise. When the app is launched in the background for an intent, it connects and waits up to 10 s for the first snapshot.
- Entities: `PrinterEntity` (saved printers) and `ProjectEntity` (project folders, id = folder path), both `IndexedEntity`, handed to Spotlight at launch and when Library reads its folders (`ProjectIndex`). Spotlight describes a project as "In your Thingforge library", with its cover's thumbnail from Library's loader (`ProjectThumbnails`, `LibraryThumbnails`), as Shortcuts shows it too.
- **Demo mode stays out of Spotlight:** while it's on, nothing from it is indexed (no sample projects, never the simulated printer), and turning it on takes the projects out, since Library shows only the samples then; the person's own printers stay. Turning it off reads Library again and puts the projects back (`ProjectIndex.contents`).
- **Opening a project** from Shortcuts or a Spotlight result (`OpenProjectIntent`) goes through the router's `forge://library/project/<location>/<path>` link to the project's page in Library (`ProjectRoute`); a folder outside Library's locations fails the intent with "… isn't in your Thingforge library any more".

## Not yet
Remote pushes (the hub's sender and the opt-in, D-13); Home Screen, Lock Screen and StandBy widgets; a Control Center control (never one that starts a print; stop asks for confirmation first, UI-21); notification actions (View, Pause with confirmation); macro-triggered alerts (`forge_notify`); a check on a real iPhone of the Dynamic Island and the time-sensitive delivery.
