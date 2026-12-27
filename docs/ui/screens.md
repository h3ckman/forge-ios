# Thingforge's screens: what each is built from, and why

**Status:** Current: the UI overhaul's Phase 1, Phase 2 and the app-wide pass, on for everyone · **Updated:** 2026-12-25 · **Part of:** forge D-63, [h3ckman/forge#212](https://github.com/h3ckman/forge/issues/212), [h3ckman/forge-ios#415](https://github.com/h3ckman/forge-ios/issues/415), [h3ckman/forge-ios#428](https://github.com/h3ckman/forge-ios/issues/428)

Each screen rebuilt in the UI overhaul, with the kit pieces it's built from, the Gallery scene or entries it's modeled on, the Apple apps it borrows from (in words: Alex's reference shots stay private), the rules that decided something, and the choices made where Apple's guidance is loose ([UI-52](../conventions/ui-structure.md#52-follow-apple-in-spirit)). The Gallery and ForgeUI are frozen references for the overhaul (Alex, 2026-12-18): new combinations live in the app, and a kit defect gets an arrangement in the app that avoids it, listed here. The kit's pieces are in [`components.md`](components.md); the Gallery is [`gallery.md`](gallery.md).

## The Printer tab

### Printer dashboard
- **Code:** `App/Sources/Printer/Dashboard/PrinterDashboardView.swift`, `PrinterDashboardColumns`, `PrinterDashboardStatus`; routes in `Printer/PrinterRoute.swift` and `PrinterDestinations.swift`.
- **Built from:** a `ScrollView` with `IdentityHeroHeader` (the printer's look), the name in `.largeTitle.bold()`, the live status line (`.headline`, rolling digits) and "model · connector · address"; the tour tip; two columns through `AnyLayout` (side by side at regular width and standard text, stacked otherwise); the status moving into `ToolbarItem(placement: .subtitle)` once it scrolls under the bar; `.toolbarTitleMenu` with a `Picker` of printers and No Printer (Export Only); the Emergency Stop at the leading end with its anchored dialog; value-based routes.
- **Modeled on:** `scene.printer-dashboard` (hero header, status to the subtitle on scroll, the columns, the title menu, the camera's zoom).
- **Apple's apps:** Home's tab (status lines under the large title; cameras as tiles showing only their age); Weather's conditions page (a hero over tiles).
- **Rules:** UI-9, UI-21, UI-50; SWIFTUI-25, SWIFTUI-41, SWIFTUI-42, SWIFTUI-56; SWIFT-7.
- **Choices within Apple's range:** an inline title over the hero, the status moving into the subtitle (Home); the title menu kept with a single printer, as the tab had it; Settings at the trailing end, where App Store, Fitness and Health put their account button (the Gallery's `SceneShell` puts it leading).
- **States:** connecting, reconnecting, can't connect (Try Again), firmware halted, starting up or offline (Restart Firmware), ready, heating, printing, paused, finished, cancelled, print error; read-only printers (no controls); export only.

### Status hero
- **Code:** `PrinterStatusHeroView`, `PrinterReadingsCardView`, `StopPrintButton`.
- **Built from:** `StatusHero` (ring) with a `MetricChip` per heater (a `Gauge` tinted with the heat scale, inside a button that opens the temperature sheet), Fan as a dial `Gauge`, Speed; actions by weight through `.actionButton`. At accessibility sizes the chips move into a `RowsCard` of link rows under the hero.
- **Modeled on:** the dashboard scene's hero and its Stop button.
- **Apple's apps:** Weather's tiles (icon and label, a big value, a gauge).
- **Rules:** UI-23, UI-42, UI-44; SWIFTUI-36, SWIFTUI-56.
- **Choices within Apple's range:** Pause or Resume filled, Stop Print bordered and destructive, its dialog naming the file and percent.
- **Kit defects avoided:** `StatusHero`'s chips cramp at accessibility sizes (#298), hence the rows card. `MetricStrip` keeps one row in the expanded layout's half column, where the Fan dial's label clips to "F…" (left as it is; for the kit).

### Temperatures card and sheet
- **Code:** `PrinterTemperaturesCardView`; `TemperatureSheetView`, `TemperatureTarget`.
- **Built from:** a `GroupBox` with `.groupBoxStyle(.card())`, `TemperatureChart` from the store's last minute of readings, and `CardRows` of heaters (link rows when the printer takes targets). The sheet: a `Form` with `NumberEntry` in the person's unit, presets as `.chip` toggles in a `FlowLayout`, X leading (`Button(role: .close)`), the check (`Button(role: .confirm)`) gray until the value is valid and changed, medium and large detents with the grabber.
- **Modeled on:** the dashboard scene's temperatures; the Gallery's editor sheets.
- **Apple's apps:** Home's New Home form (X leading, the check gray until it's valid).
- **Rules:** UI-16, UI-17, UI-32, UI-50, UI-51; SWIFTUI-45, SWIFTUI-51, SWIFTUI-55.
- **Choices within Apple's range:** rows under the chart, so a heater can be set even with the chips off screen; presets fill the field and the check sends it.

### Camera card and live view
- **Code:** `PrinterCameraCardView`, `PrinterCameraLiveView`, `CameraStillFeedView`, `PrinterCameraPictureView`, `PrinterCamera`.
- **Built from:** `CameraTile` in a plain button with `.zoomSource`, its still refreshed once a second by a `TimelineView` while on screen; the live view a `fullScreenCover` with `.zoomTransition`: the picture with `.zoomableMedia`, `MediaScrim`s, `PrintStatusOverlay`, `CameraStateMessage`, the camera's name as the title with a camera menu, `Button(role: .close)`, Actual Size in the overflow, Pause and Stop on glass in a `GlassEffectContainer` (stacked at accessibility sizes); dark.
- **Modeled on:** the Gallery's `GlassMediaLiveView` (`kit.live-camera`) and the dashboard scene's camera.
- **Apple's apps:** Home's camera viewer (glass X leading, the camera's name with a chevron menu, a subtitle, letterboxed on black).
- **Rules:** UI-33, UI-48; SWIFTUI-59, SWIFTUI-67, SWIFTUI-76, SWIFTUI-77.
- **Choices within Apple's range:** stills from the printer host, not video (streams wait for cameras from anywhere, forge#141).
- **Kit defects avoided:** `CameraTile` clips its name and age at accessibility sizes, so they show as text under the tile there.

### Health and last-job cards
- **Code:** `PrinterHealthCardView`, `LastJobCardView`.
- **Built from:** `NavigationLink(value:)` with `.buttonStyle(.card)` once there's something behind it, else a `GroupBox` card; the severity as a symbol, a color and words; a spinner while checking; the health tip.
- **Modeled on:** the Gallery's tappable cards (`kit.card`).
- **Rules:** UI-42, UI-50; SWIFTUI-41.
- **Choices within Apple's range:** the whole card opens its page, in place of separate Details and Logs buttons.

### Send G-code and export only
- **Code:** `SendGCodeCardView`, `PrinterExportOnlyView`, `Printer/GCodeSending.swift`.
- **Built from:** a card with the staged file and its actions in a `ViewThatFits` (Upload and Print… filled; Send to Printer, Save to Files or SD Card…, Share bordered); with no printer, a centered `ContentUnavailableView` with Choose G-code… filled and links to set up a printer and to help.
- **Modeled on:** the Gallery's empty states (`kit.content-states`).
- **Apple's apps:** Health's Records (a filled action in an empty state).
- **Rules:** UI-22, UI-23; forge D-17, D-36.

### Print accessory and sidebar rows
- **Code:** `App/Sources/System/PrintStatusAccessoryView.swift`, `Printer/Dashboard/PrintStatusAccessoryText.swift`; `Printer/SidebarPrinterRowView.swift`.
- **Built from:** `AccessoryStatus` (the printer's symbol, name, progress and time left, a ring, attention) in a plain button that opens the Printer tab, with Pause or Resume beside it; the sidebar row a `Label` with the printer's `IdentityBadge`.
- **Modeled on:** `SceneShell`'s print accessory; the identity entries.
- **Apple's apps:** Music's mini player (its play button beside the track).
- **Rules:** UI-6, UI-36, UI-42; SWIFTUI-81, SWIFTUI-84.
- **Choices within Apple's range:** Pause kept beside the status, as the bar had it (UI-52: nothing a person has is lost).

## Printer setup

### Printers
- **Code:** `Printer/Setup/PrintersView.swift`, `PrinterRowView.swift`.
- **Built from:** a `List` of row buttons (`LabeledContent`, `Label`, `IdentityBadge(.small)`), `PrinterStateBadge` on the connected printer only, swipe to Forget with a `confirmationDialog(presenting:)`; an empty `ContentUnavailableView` with Add Printer filled; + in the toolbar zooming into the Add sheet.
- **Modeled on:** the Gallery's Add Printer scene (the Printers page, its empty state, + growing the sheet) and the Settings scene's Printers page.
- **Apple's apps:** Find My's Devices (round icon, name, a line, status); Settings' account rows.
- **Rules:** UI-21, UI-22, UI-23, UI-36, UI-44, UI-51; SWIFTUI-33, SWIFTUI-52.
- **Choices within Apple's range:** the state shows only on the connected printer, as Find My shows one live device; rows aren't `StatusRow`, which needs a state for every row.

### Add Printer
- **Code:** `AddPrinterSheetView.swift`, `AddPrinterRoute.swift`, `PrinterNotFoundSectionView.swift`, `DiscoveredPrinter+Setup.swift`.
- **Built from:** `TaskSheet` and a `Form`: printers found as `IconTileRow`s in `NavigationLink(value:)` (already added marked, unsupported dimmed with their note), Looking… with a spinner in place, Local Network blocked with Open Settings, nothing found with the zeroconf help, and Enter an Address (one row; the step has a Connector menu).
- **Modeled on:** the Gallery's Add Printer scene (On This Network, Other Ways, the privacy footer).
- **Apple's apps:** Home's Add Accessory (searches at once, a help step for what isn't shown).
- **Rules:** UI-10, UI-15, UI-16, UI-17, UI-21, UI-22, UI-26; SWIFTUI-41, SWIFTUI-42.
- **Choices within Apple's range:** from Settings the sheet opens over the Settings sheet, breaking UI-15's one sheet at a time; from the Printer tab it's one sheet.

### Connection step
- **Code:** `PrinterConnectionStepView.swift` and its sections: `PrinterIdentitySectionView`, `PrinterConnectionSectionView`, `PrinterTestSectionView`, `PrinterMachineSectionView`, `PrinterHardwareSectionView`, `PrinterFieldRowView`; the logic in `PrinterDraft.swift` and `PrinterConnectionTest.swift`.
- **Built from:** a `Form`: the badge with the name field, a color menu ("From the Name" or a color), connector, address, `SecureField` key and OctoPrint's key request; Test Connection, which really connects (15 s limit) and fills the empty machine fields; build volume as `TextField(value:format:)`; confirm enabled once valid.
- **Modeled on:** the Add Printer scene's connection step.
- **Apple's apps:** Settings' and Contacts' edit rows.
- **Rules:** UI-16, UI-17, UI-20, UI-44; SWIFTUI-25, SWIFTUI-45.
- **Choices within Apple's range:** the test's result ("model · firmware · host") in the section's footer.

### Printer Settings
- **Code:** `PrinterSettingsSheetView.swift`, `PrinterSettingsHeaderView.swift`, `PrinterSettingsRoute.swift`.
- **Built from:** `TaskSheet` (X leading, the name as inline title, the check gray until changed and valid); a header of `IdentityBadge(.large)`, name, `PrinterStateBadge` and connector · address; the name row; Look, pushing the kit's `PersonalTouchEditor`; the connection and hardware sections; Forget Printer alone at the end with its dialog.
- **Modeled on:** `kit.identity-editor`; the Add Printer scene's sections.
- **Apple's apps:** Home's accessory settings (icon, name and status on top; Remove alone in the last section with a footer).
- **Rules:** UI-16, UI-17, UI-21.
- **Choices within Apple's range:** the X leading, since an editor's check takes the trailing spot (UI-16).
- **Kit gaps worked around:** `PersonalTouchEditor` returns the photo as an `Image`, so the app redraws it to save it (resolution and metadata are lost); it also re-picks the name's look on every keystroke, which `PrinterDraft` ignores while the look follows the name.

## Printing and the printer doctor

### Before Printing (the preflight)
- **Code:** `Printer/Preflight/PreflightView.swift`, `PreflightCheckRowView.swift`, `PreflightRow.swift`, `PreflightCameraView.swift`, `PreflightRoute.swift`, `PreflightStart.swift` (the start and its outcome, which the plate keeps outside the page).
- **Built from:** a `Form`: File, Made for (the printer the file was made for, or *Not known*: information, not a check) and Printer as `LabeledContent` (the printer with its `IdentityBadge`); the checks as `Label` rows, or `Toggle`s for what the person confirms; the bed's `CameraTile` still; `.stickyBar(.bottom)` with Start Print full width, and a failure's words above it, so Start Print works as Retry.
- **Modeled on:** `kit.task-sheet` (the bar), `kit.camera-tile`, `kit.state-changes`.
- **Apple's apps:** Health's checklist (a symbol and words per item); Health's questionnaire start (the full-width button at the bottom, gray until the consent row is ticked).
- **Rules:** UI-16, UI-23, UI-24, UI-42, UI-44; SWIFTUI-28, SWIFTUI-45, SWIFTUI-52, SWIFTUI-54; forge D-17 (only Start Print calls `uploadAndPrint`).
- **Choices within Apple's range:** an X when it's a sheet, Back when pushed (from the G-code viewer and Library's print sheet through `navigationDestination(item:)` on their own stacks; from the plate's hand-off as a page on the inspector's path, `PlateBeforePrintingView`, which adds the reason when the plate's slice can't start).

### Printer Health
- **Code:** `Printer/Doctor/PrinterHealthPageView.swift`, `PrinterFindingRow.swift`, `PrinterFindingRowView.swift`, `PrintJobRowView.swift`, `JobEnd+Look.swift`.
- **Built from:** an inset `List`: a summary row, then Findings, Recent Jobs and Logs sections; each finding a whole-row `NavigationLink(value:)` ending in "Show in the Log (n places)"; Check Again in the toolbar.
- **Modeled on:** `kit.rich-rows`, `kit.siri-why-failed` (cause, next step, log line).
- **Apple's apps:** Health's checklist; Settings' iCloud+ status rows.
- **Rules:** UI-10, UI-42, UI-44; SWIFTUI-41, SWIFTUI-44.

### Printer Log
- **Code:** `Printer/Doctor/LogTextView.swift`, `LogLineRowView.swift`, `LogWorkBarView.swift`.
- **Built from:** a plain `List` in a `ScrollViewReader`; `.searchable`; a Filter menu (level, log, Share, open in the browser); `.stickyBar(.bottom)` for work in progress with Stop; `LogBrowser` unchanged.
- **Modeled on:** `native.search`, `kit.filtered-empty-state`.
- **Apple's apps:** Quick Look's find bar.
- **Rules:** UI-42 (errors and warnings by symbol and color, evidence lines flagged), UI-44; SWIFTUI-25, SWIFTUI-28, SWIFTUI-50.

### Search's printer Files, Macros and History
- **Code:** `Search/PrinterRemoteListView.swift`, `PrinterFilesListView.swift`, `PrinterFileRowView.swift`, `PrinterMacrosListView.swift`, `PrinterMacroRowView.swift`, `PrinterHistoryListView.swift`, `PrinterHistoryRowView.swift`, `PrinterHistoryDay.swift`, `PrinterJobOutcome.swift`.
- **Built from:** the kit's `ContentStateView` (not connected, loading as redacted rows, couldn't load with Retry, empty) around a `List`; History by day in a plain `List`; `.refreshable`.
- **Modeled on:** `kit.content-states`, `native.sections`.
- **Apple's apps:** Safari's History (rows by day); Files (name with date and size).
- **Rules:** UI-22, UI-42, UI-47.
- **Pushed by:** `SearchRoute` in the rebuilt Search (Phase 2, D3), with Files' See All from the results filtered to the query.

## The print outside the app

### Live Activity: Lock Screen
- **Code:** `Packages/LiveActivityShared/Sources/LiveActivityShared/PrintActivityLockScreenView.swift`, `PrintPhaseBadgeView`, `PrintActivityAnswerView`, `PrintActivityFactsView`, `PrintActivityHeatersView`, `PrintActivityStyle+Kit`; drawn by `PrintActivityWidget`, with the printer's `look` that `App/Sources/System/PrintActivityController.swift` sets in the attributes.
- **Built from:** a header of `IdentityBadge(.small)` in the printer's color, its name, and the phase as a still `Label` capsule tinted by the phase; the file in `.headline` with the countdown or percent; a `ProgressView` tinted by the phase; a facts line (percent · layer, then "Done about 14:32") in a `ViewThatFits`; then the message, the heaters on `HeatScale`, or the stale note.
- **Modeled on:** `native.live-activity` (the Lock Screen and stale variants).
- **Apple's apps:** Clock's timer and Maps' directions on the Lock Screen (one live number trailing, the rest in a quiet line).
- **Rules:** UI-32, UI-35, UI-36, UI-42, UI-44, UI-51; SWIFTUI-19, SWIFTUI-24, SWIFTUI-70; HIG Live Activities (160 pt, 14 pt margins).
- **Choices within Apple's range:** facts as one line rather than `CardRows`, whose 44 pt rows can't fit 160 pt; text capped at `.xLarge`; "Not up to date. Open Thingforge to check." when stale, since the state carries no update time.
- **Not yet:** the person's temperature unit (the extension can't read it, so it shows °C); "Updated n min ago"; a check on a real Lock Screen.

### Live Activity: Dynamic Island
- **Code:** `PrintActivityWidget+KitIsland.swift`, `PrintActivityRingView.swift`.
- **Built from:** compact leading and minimal, a ring in the printer's color around the phase's symbol; compact trailing, the countdown or percent in that color; expanded, the phase capsule and percent leading, an `IdentityDot`, the name and time left trailing, the file in the center, and the bar with one line (stale note, message, or layer and heaters); the key line in the printer's color.
- **Modeled on:** `native.live-activity` (compact, minimal and expanded variants).
- **Apple's apps:** Clock's timer in the island (a ring leading, the countdown trailing, one color).
- **Rules:** UI-32, UI-42; HIG Live Activities (one updating piece of information; no continuous animation).
- **Choices within Apple's range:** the heaters stay on the expanded island's bottom line, as the island had them before the rebuild (UI-52).
- **Not yet:** a check on a device.

### Siri: printer snippets
- **Code:** `App/Sources/Intents/PrinterSnippetView.swift`, `PrinterSnippets.swift`, `PrintStatus+Printer.swift`, `DisplayUnits+Saved.swift`; used in `PrinterIntents.swift`.
- **Built from:** `PrintStatusSnippet` filled from `PrinterDashboardStatus` (the printer's look, state, file, progress, time left as the headline, layer, heaters in the person's units, the reason for an error or a pause); `ConfirmationSnippet` in Pause and Resume's confirmation; `SnippetMessage` when the print can't be paused or resumed.
- **Modeled on:** `scene.ask-siri` ("How's my print?", "Pause it" and its declined answer).
- **Apple's apps:** Siri's Weather and timer answers.
- **Rules:** UI-28, UI-32, UI-42, UI-51; HIG Snippets (under 400 pt, no repeating the dialog).
- **Choices within Apple's range:** text capped at `.xxxLarge` to stay under 400 pt; the confirmation card names the action, its consequence and the printer, while the dialog names the file and percent; no status card after a successful Pause or Resume, since the printer may not have caught up.
- **Not yet:** a check with Siri on a device.

## Settings

### Settings
- **Code:** `App/Sources/Settings/AppSettingsView.swift`, `SettingsRoute`, `SettingsTileLabel`, `SettingsHelpSection`, `SettingsDeveloperSection`, `DefaultMaterial`; presented from `RootView.swift`.
- **Built from:** `NavigationStack(path:)` with `navigationDestination(for: SettingsRoute.self)`; a large title with `Button(role: .close)` trailing; a `Form` of `IconTileRow`s in `NavigationLink(value:)` (Printers with the selected printer's live line and the count; Notifications); `.menu` pickers for temperature and length; an `.inline` Appearance picker; a `.navigationLink` Default Material picker; AI, Sources and Hidden; Help (Show Tips, Reset Tips, Help Pages, the welcome, Problem Reports with the unseen count); Demo Mode; Developer; About (version, Source Code ↗, Licenses).
- **Modeled on:** `scene.settings`, `kit.settings-form`.
- **Apple's apps:** Settings' Accessibility (full-color tiles); Maps' Preferences (large title, X trailing, inline single choice with a footer); Settings' About (version and build).
- **Rules:** UI-15, UI-16, UI-25, UI-36, UI-53; SWIFTUI-41, SWIFTUI-42, SWIFTUI-45, SWIFTUI-52; SWIFT-7.
- **Choices within Apple's range:** the welcome opens from the root once Settings has closed, not over it (UI-15); tiles on the top-level rows, plain rows in Developer; units as menus, Appearance inline, the material pushed.

### Notifications
- **Code:** `SettingsNotificationsView`, `SettingsNotificationToggle`, `PrintNotificationKind+Settings`; `NotificationPermission`, where the page reads and asks for iOS's permission (`.system`; its snapshot passes a fixed answer); the new kind in `System/PrintNotifications.swift` and `PrintMonitor.swift`; the Live Activity switch in `PrintActivityController.swift`.
- **Built from:** permission rows with their footers; one `Toggle` per kind with an `IconTile` in the printer state colors, its line, and "Time Sensitive" under it; Ready to Print (sent once per heat-up, never during a print); the Live Activity toggle in its own section.
- **Apple's apps:** Settings' Notifications for an app (allow first; Time Sensitive marked).
- **Rules:** UI-25, UI-36; SWIFTUI-52.
- **Choices within Apple's range:** switches show off and disabled while iOS doesn't allow notifications.

### AI, Discover Sources, Hidden, Licenses, Developer
- **Code:** `SettingsAIView`, `SettingsLocalModelSection`, `SettingsAIAdvancedView`, `AIServices+Settings`; `SettingsDiscoverSourcesView`, `SettingsHiddenView`; `Licenses/` (`SettingsLicensesView`, `SettingsLicenseGroupView`, `SettingsLicenseTextView`, over `LicensesModel` and `LicenseCatalog`); `SettingsDeveloperSection`, `SettingsAnimationSpeedView`.
- **Built from:** AI as an inline `Picker` with its footer and every on-device model state (download, waiting, progress, ready, delete with its dialog, failure); Advanced behind a value link (the Claude toggle, the key, where requests go). Sources as `LabeledContent` rows with Sign In or Out in the row and Browse in Safari ↗. Hidden as a `List` with swipe and Edit, `ContentUnavailableView` when empty. Licenses as a grouped `List` with search over every name and license, its long groups (OrcaSlicer's, the Rust libraries, the fonts) on pages of their own with their counts, each row a value link to selectable text; a package whose texts can't be read says so in its section. Developer's switches each explained; Animation Speed with a `Slider` and segmented presets.
- **Apple's apps:** Home's Apple Intelligence (the explanation with the choice); Settings' account rows.
- **Rules:** UI-10, UI-20, UI-21, UI-23, UI-25, UI-28, UI-39, UI-47; forge D-23.

## First launch and help

### Welcome
- **Code:** `App/Sources/Welcome/WelcomeScreenView.swift`, `View+WelcomeScreen.swift` (`welcomeScreenOnLaunch`, `welcomeScreenSheet`), from `RootView.swift`.
- **Built from:** `WelcomeScreen` with `PrintedMark(.mark)` printing itself in (finished at once with Reduce Motion); the title, the D-36 line ("Every tab works on its own: no printer or account needed."), three feature tiles (Discover, Create, Print), a note naming the device with Learn More pushing the privacy page; Continue (Done when reopened); Try the Demo Printer the first time, while demo mode is off.
- **Modeled on:** `scene.first-launch`, `kit.welcome-screen`.
- **Apple's apps:** Apple Support's first launch (three rows, the privacy note above a full-width Continue).
- **Rules:** UI-15, UI-23, UI-24, UI-26, UI-39; forge D-25, D-36, D-49.
- **Choices within Apple's range:** a full-screen cover at compact width and a form sheet at regular width, with no swipe-away; Learn More inline in the note.
- **Kit gap:** at iPhone landscape the kit's hero stays full size and the title scrolls under the bar.

### What's New and the notification primer
- **Code:** `Welcome/WhatsNew.swift`, `WhatsNewView.swift`, `NotificationPrimer.swift`, `NotificationPrimerView.swift`; the primer shown by `Printer/Preflight/PreflightView.swift`.
- **Built from:** `WhatsNewSheet`. What's New: "Thingforge <version>", three tiles (the Printer tab, the printer's look, Appearance and Units), Continue; once per version, never on a first install. The primer: a bell hero, Finished or Stopped and Ready to Print, the note on when notifications arrive, Turn On Notifications filled, Not Now; it replaces the preflight's content in place after the first successful start (no sheet on a sheet, UI-15), only while iOS hasn't asked.
- **Modeled on:** `kit.whats-new-sheet`, `kit.camera-permission-primer`, `scene.first-launch`.
- **Apple's apps:** Pages' What's New; Apple Support's notification pre-prompt.
- **Rules:** UI-15, UI-23, UI-24, UI-26.

### Tips
- **Code:** `Help/TipsSetting.swift` (`TipsSetting.tour`), `Discover/DiscoverTips.swift`, `Printer/TourPrinterTip.swift`, `Printer/Dashboard/PrinterDashboardView.swift`, `Plate/PlateSliceButtonView.swift` (the first-slice tip; `FirstSliceTip` and `WorkspaceGesturesTip` are declared in `Plate/PlateTips.swift`).
- **Built from:** the tour's tips in a `TipGroup(.ordered)`, inline `TipView`s read from its `currentTip` (Discover's first, then the Printer tab's); `.popoverTip` on the plate's Print… or Export… for the first slice. Every other tip and its rules are unchanged.
- **Modeled on:** `kit.tips`, `scene.first-launch`.
- **Apple's apps:** Clips (a tooltip pointing at the record control).
- **Rules:** UI-27; SWIFTUI-60.
- **Choices within Apple's range:** tips that explain a page stay inline; only the tip that teaches a control is a popover.

### Help Pages and a help page
- **Code:** `Help/HelpPagesView.swift`, `HelpShelf.swift`, `HelpArticleView.swift`; the sheet in `Help/OpenHelp.swift`.
- **Built from:** a `List` in sections (Getting Started, Making, Printing, More), `.searchable` with `ContentUnavailableView.search`; a page as a `ScrollView` held to a readable line length, headings and lists in text styles, `forge-help://` links pushed in place; the help sheet with `Button(role: .close)` trailing. Settings pushes pages by value (`SettingsRoute.helpPage`).
- **Modeled on:** `kit.settings-form`; the Gallery's search states.
- **Apple's apps:** Apple Support's article reader.
- **Rules:** UI-16, UI-22, UI-51; SWIFTUI-41.

### Problem Reports
- **Code:** `App/Sources/ProblemReports/` (`ProblemReportListView`, `ProblemReportRowView`, `ProblemReportView`, `ProblemReportRouteView`, `PerformanceSummaryView`, `ProblemReportOfferView`); from `Settings/AppSettingsView.swift` and `RootView.swift`.
- **Built from:** a `Form` of `IconTileRow`s per grouped report (bold while unread; date, version, count, Sent), swipe to delete, the offer toggle explained, Performance, Delete All with its anchored dialog; the report page with what Thingforge was doing, where, the raw report and what's sent, then Send Report…, Email and Delete; the offer as a sheet with Not Now leading. Pushed by value (`SettingsRoute.problemReport`, `.performance`).
- **Modeled on:** `scene.settings`, `kit.settings-form`.
- **Apple's apps:** Settings' Analytics Data (reports, then the raw text).
- **Rules:** UI-16, UI-21, UI-22, UI-25, UI-30; SWIFTUI-41; forge D-60.

## The model page (Phase 2, D1)

### The model page
- **Code:** `App/Sources/ModelPage/` (`ModelPageView`, `ModelMediaView`, `ModelMedia`, `ModelPageActionsView`, `ModelFactsView`, `ModelFit`, `ModelSizesView`, `ModelLicenseCardView`, `ModelNotesView`, `ModelFilesCardView`, `ModelLinksCardView`, `ModelViewerCoverView`, `ModelPageWork`, `ModelPageSubject`, `ModelPageRoute`, `View+ModelPageDestination`); pushed by Discover's and Search's `RebuiltCatalogDestinations`.
- **Built from:** a `ScrollView` with full-bleed pictures in a paged `TabView` under `MediaScrim(.top)`; View in 3D on glass (`GlassEffectContainer`, `.zoomSource`); the name in `.largeTitle.bold()`; Print… filled (`.actionButton(.primary, fillsWidth:)`) and Download, which becomes a non-interactive "In Library" with the project's name under it; facts in `MetricStrip`, with the fit in words; an Original's sizes in a `RowsCard`, the ones its generator offers in the order the Originals listed them, with the manifest's line for each under the card, checked and built by Sampo3D's core (`BuiltOriginal`); `ExpandableText`; the license as a `GroupBox` card with ↗; Files as a `RowsCard` of menus (View in 3D, Print…); links as `.linkRow(.web)`; the title fading into `ToolbarItem(.title)` with `.scrollEdgeEffectStyle(.soft)`; a compact Print… in the bar once the big one scrolls away; View in 3D as a dark `fullScreenCover` with `.zoomTransition`, the model in ModelViewerWGPU's `ModelView` (Sampo3D's viewport and wgpu renderer, on black).
- **Pictures, in order:** photos, then the catalog's renders, then a still render of the file on the device, then art; link-only models say "Get on <Site> ↗".
- **Modeled on:** `scene.model-page`; `kit.cards`, `kit.card-states`, `kit.content-states`.
- **Apple's apps:** App Store's product page (full-width art under glass buttons, one filled capsule, a stat strip, a compact button in the bar once scrolled, "more" on the description).
- **Rules:** UI-10, UI-23, UI-24, UI-42, UI-44, UI-47, UI-50, UI-51; SWIFTUI-41, SWIFTUI-47, SWIFTUI-59; SWIFT-3, SWIFT-7.
- **Choices within Apple's range:** with no picture, art fills the top and View in 3D moves under the title as a bordered button; at accessibility sizes the facts become rows and Save moves to the overflow.
- **Not yet:** the turning 3D hero (#220); "More by" as a shelf (the catalogs can't list it, so it's a link); Like (#376); where a Library file came from.

## The Library root (Phase 2, L1)

### The root and the browser
- **Code:** `App/Sources/Library/` (`LibraryView`, `LibraryRootToolbar`, `LibraryBrowserView`, `LibraryBrowserSection`, `LibraryDestinationView`, `LibraryGridView`, `LibraryListView`, `LibraryColumnsView`, `LibraryCardView`, `LibraryRowView`, `LibraryFolderArtView`, `LibraryItemMenuView`, `LibraryItemPreviewView`, `LibraryItemActions`, `LibraryKindMenuView`, `LibraryViewOptionsMenuView`, `LibraryAddMenuView`, `LibrarySaveLocationMenuView`, `LibrarySelectMode`, `LibrarySelectionActionsView`, the states' views, `LibraryFileTransfer`, `LibraryImporter`); its tab in `RootView.swift`.
- **Built from:**
  - **The title:** a large "Library" with the count in `.navigationSubtitle` and the save location as `.toolbarTitleMenu`.
  - **The toolbar:** Select leading as a text button; Sort & View (`arrow.up.arrow.down`) and Add (`plus`) as one glass group; Settings as a glass circle last.
  - **The kinds:** All · Models · G-code · Scans in a `HorizontalMenu` inside `.stickyBar`, hidden while searching, selecting or empty.
  - **Search:** `.searchable` with the kinds as `.searchScopes`.
  - **The browser:** Icons (`ModelCard`s, folders as a 2×2 mosaic), List (`MediaRow`s with kind, size and date chips), and Columns on iPad.
  - **Menus:** context menus with a preview, led by View in 3D, Print… and Share.
  - **Selecting:** `.selectMode`, with Share and Show in Files in the bottom bar.
  - **States:** loading by printing in, `FilteredEmptyState`, and the reading status in the footer.
- **Modeled on:** `scene.library`; `kit.collection-browser`, `kit.cards`, `kit.card-sizes`, `kit.card-states`, `kit.tile-to-page`, `kit.nested-menus`, `kit.filtered-empty-state`, `kit.printing-placeholder`; `native.context-menus`, `native.search`.
- **Apple's apps:**
  - **Files:** a context menu that opens with three icon-over-label actions side by side; a "more" menu with view modes, then sort fields, each with a check.
  - **Photos:** one menu for sort, filter and view options, with a Select capsule beside it.
  - **Journal:** the count under the large title, and a card topped by a tile mosaic, simplified here to 2×2.
- **Rules:** D-12 (Share and Show in Files only; nothing renames, moves or deletes); UI-12, UI-42; SWIFTUI-27, SWIFTUI-35, SWIFTUI-41, SWIFTUI-52.
- **Choices within Apple's range:**
  - Pull to refresh sits on the scroll view itself, inside the sticky bar; outside it, iOS 27.2 drew the chips partway down the page.
  - At accessibility sizes, rows drop the thumbnail and wrap their chips.
- **Pages:** the project and folder pages, Get Info, the print sheet, plates in progress and the iPad sidebar's rows are L2's, below.

## Library pages (Phase 2, L2)

### Project page, folder pages, Get Info, the print sheet, plates in progress, save location, the iPad sidebar
- **Code:** `App/Sources/Library/` (`LibraryProjectPageView`, `LibraryProjectHeroView`, `LibraryContinueDraftButtonView`, `LibraryDraftOpener`, `LibraryGCodeRowView`, `LibraryScanRowView`, `LibraryFileRowView`, `LibraryPathMenuView`, `LibraryInfoPageView`, `LibraryInfoFacts`, `LibraryPrintSheetView`, `LibraryContinueCardView`, `LibraryPlatesInProgressView`, `LibraryPlateRowView`, `FirstSaveNoteSheetView`, `FirstSaveNoteSheetPresenter`, `SaveLocationPickerView`, `SidebarLibraryKindLabelView`, `SidebarLocationRowView`, `LibraryPagesPreviews`); reached from `LibraryView`, `LibraryDestinationView`, `LibraryBrowserView`, `LibraryColumnsView` and `RootView.swift`.
- **Built from:**
  - **The project page:** an inset-grouped `List` at a readable width; the cover at 4:3 with View in 3D on glass over its corner; the name in `.title2.bold()`; Print… filled full width (a `Menu` of models when there are several), or a saved draft's Continue in its place, bordered under Print… when there's G-code, with a `confirmationDialog` on it when Create holds an unsaved draft; then G-code rows with a secondary Print… each, scans, the files as Library's rows with their menus and a Get Info swipe (G-code says the printer it was sliced for and when, never the folder slicing named after the time), and Show in Files; a section with nothing in it isn't drawn. Get Info in the bar.
  - **Folder pages:** L1's browser, with a `.toolbarTitleMenu` path: the folder as a disabled header, the folders above, Library, then Get Info and Show in Files.
  - **Get Info:** its own stack in L1's inspector, titled Info, with an X; the picture, the name, "kind · size", Print… filled and View in 3D beside it at equal widths, or under it when a label would wrap on a phone (`ViewThatFits` over `LibraryButtonPairLayout`); Information as `LabeledContent` rows from `LibraryInfoFacts` (G-code's three redacted until read); a project's G-code and scans; Show in Files.
  - **The print sheet:** its own stack, titled Print or Export, with an X; a `Form` with the file, the printer (its `IdentityBadge` in the header), Export (`ShareLink`, Save to Files or SD Card…); Print… full width in `.stickyBar(.bottom)`, pushing Before Printing.
  - **Plates in progress:** Continue as one `.card` button with See All; Plates in Progress as a sheet of `MediaRow`s with a Discard swipe and Edit to discard several; every Discard asks in a `confirmationDialog`.
  - **Save location:** the first-save note as a medium-detent sheet with two full-width buttons; Save To as a menu `Picker` ending in Choose a Folder….
  - **The iPad sidebar:** Models · G-code · Scans, and each location with "Saving here"; each opens `LibraryView(filter:)`.
- **Modeled on:** `kit.task-sheet`, `kit.cards`, `kit.nested-menus`; `native.context-menus`; `scene.model-page` for View in 3D on glass.
- **Apple's apps:**
  - **Files:** Get Info's X and centered "Info", the picture leading, the name big over "kind · size", one filled capsule, and an Information section of label and value rows; the title's path menu, headed by the folder with "Folder · size".
  - **Books:** Home's Continue, one rounded card with the cover, the title and progress in words.
- **Rules:** D-12 (discarding a plate in progress is Library's only removal, and it asks); UI-10, UI-16, UI-21, UI-23, UI-24, UI-33, UI-42, UI-51; SWIFTUI-25, SWIFTUI-29, SWIFTUI-41, SWIFTUI-52, SWIFTUI-54, SWIFTUI-55.
- **Choices within Apple's range:**
  - Choosing a folder in the path menu rebuilds the stack down to it, so Back walks up the folders as in Files.
  - Get Info's actions come from `LibraryItemActions`: Print… leads where there is one, else View in 3D.
  - The first-save note has no X: it rests at a detent, and a swipe down counts as Keep on This Device.
  - With the printer connected and able to print, its section says Connected, so the section is never empty.
- **Not yet:**
  - Save To has no caller: whoever saves (C1, C3) adopts it.
  - The snapshot step's references (`library-p2-*`).

## Discover (Phase 2, D2)

### Discover's home, lists and categories, the sources sheet
- **Code:** `App/Sources/Discover/Home/` (`DiscoverHomeView`, `DiscoverHomePhase`, `DiscoverHeroCardView`, `CatalogModelCardView`, `CatalogCardMenuView`, `CatalogFitMark`, `CatalogShelfSectionView`, `CatalogBrowserEntry`, `DiscoverColumns`, `DiscoverSourceNoteView`, `CatalogError+Explained`, `CatalogListPageView`, `CatalogShelfPageView`, `CategoryPageView`, `RebuiltCatalogDestinations`, `DiscoverSourcesSheetView`, `View+DiscoverSourcesSheet`, `DiscoverHomePreviews`); `App/Sources/Shared/` (`CategoryTileView`, `CategoryLook`); `failures` in `DiscoverModel`; its tab in `RootView.swift`.
- **Built from:**
  - **The home:** a `ScrollView` on the grouped background inside `ContentStateView`, redacted shelves while it loads; the tips inline; stories as full-bleed `EditorialCard`s in a `Shelf` paging one at a time, with no placeholder symbol under the words while the art loads; Featured, Thingforge Originals, Continue, each signed-in site, the other lists and Saved as `SectionHeader` over `Shelf`, with See All as a value link; Browse by Category as two rows of `CategoryTileView`s; From Other Sites as a card; the Featured list's date.
  - **Cards:** `ModelCard` with `CatalogArtwork`, its marks the fit (fits turned is ours), the license and Made with AI; a context menu with a preview (Save, Share, Hide This Model). Every card and tile is a zoom source under its route.
  - **A failed source:** a card in its shelf's place, with the explanation and Try Again, or Sign In when the site wants it.
  - **Lists:** `CollectionBrowser` grids; the next page loads as the last card shows, with Loading more… and its failure in a bottom banner.
  - **A category:** a large title, then a shelf per source with See All into that source's list.
  - **The sources sheet:** Settings' Sources page in its own stack, titled inline, with an X leading.
- **Modeled on:** `scene.discover`; `kit.shelf`, `kit.shelves-and-headers`, `kit.cards`, `kit.card-sizes`, `kit.card-states`, `kit.content-states`, `kit.collection-browser`.
- **Apple's apps:**
  - **App Store:** Today's one big card at a time, its words on the art; Browse Categories as rows of tinted tiles with a drawing at the top and a bold white name at the bottom.
  - **Games:** the hero paging one at a time with the next section starting right under it.
  - **Books:** each section a title with a gray line under it saying why it's there.
- **Rules:** UI-3, UI-16, UI-22, UI-41, UI-44, UI-47, UI-50; SWIFTUI-27, SWIFTUI-28, SWIFTUI-35, SWIFTUI-41, SWIFTUI-52, SWIFTUI-59.
- **Choices within Apple's range:**
  - Browse by Category pushes the category in Discover's own stack, where it used to jump to Search.
  - The home's messages (offline, failed, empty) fill the screen inside the scroll view, so pull to refresh still works under them.
  - At the accessibility sizes every shelf shows one card across, and the tiles one column.
- **Not yet:**
  - The snapshot step's references.

## Search (Phase 2, D3)

### Search's landing, results and recent searches
- **Code:** `App/Sources/Search/` (`SearchPageView`, `SearchLandingView`, `SearchResultsView`, `SearchResultsLayout`, `SearchScope`, `SearchRoute`, `SearchDestinations`, `SearchRecents`, `SearchRecentsListView`, `AppSearchField`, `AppRouter+TakeSearchQuery`, `SearchPreviews`); `PrinterFilesListView`'s `matching` filter; from `RootView.swift`.
- **Built from:**
  - **The field:** `AppSearchField`, on the search tab's content at compact width (the Search circle becomes the field) and in the page's drawer at regular width, never both; scopes (All, Thingforge, each signed-in site) on text entry.
  - **The landing:** a `ScrollView` on the grouped background: the sign-in card inline; Suggested as a shelf of Featured model cards, as Discover draws them; Recent Searches, the latest three with Clear, and See All past three; Browse by Category as an adaptive grid of `CategoryTileView`s; then Sources (`IconTileRow`s, Sign In in a site's row), Your Library with counts, Printer (by capability) and Help, each a `SectionHeader` over a `RowsCard`, two across at regular width.
  - **Results:** an inset `List` at a readable width: `TopResultRow` (kind "Model"), Your Library as Library's rows, each source with See All in its header and its attribution as the footer, rows as `MediaRow`s with "creator · license" and the fit as a chip with its symbol and word; Printer Files and Help in scope All; "Searching <sites>…" while sources are out.
  - **A failed source:** its section stays, with D2's explanation and Try Again (that source again) or Sign In.
  - **Recent searches:** up to 20 on this device (`search.recents`), kept when a result or See All opens or Search is pressed; See All lists them all, with swipe to remove and Clear.
- **Modeled on:** `SceneSearchPage` and `ShellSearchField` in `scene.shell`; `native.search`; `kit.rich-rows`, `kit.catalog-sign-ins`, `kit.content-states`.
- **Apple's apps:**
  - **App Store:** Search's landing, a large title and the field, a few suggested rows with an icon, a name and a line, then Browse as two columns of tinted tiles with a drawing and a bold name.
  - **News:** results in sections with See More at the trailing end, the rows inside one rounded group, a close circle beside the active field.
  - **TV:** results as rows with a poster, a title and a gray line of kind and details.
- **Rules:** UI-10, UI-11, UI-36, UI-42, UI-44, UI-47, UI-51; SWIFTUI-14, SWIFTUI-41, SWIFTUI-42, SWIFTUI-49, SWIFTUI-50.
- **Choices within Apple's range:**
  - Recent searches sit under Suggested as three short rows, so Suggested and the tiles stay the page's weight; they aren't search suggestions, which would cover the page while the field is focused.
  - Rows in results push without a zoom: the same model can show in two sources' sections.
  - Help pages open in the rebuilt reader (`HelpArticleView`).
  - Your Library's See All opens Library, since Library's search can't take a query yet.
- **States:** landing signed in, with the sign-in card, with no sites in this build, with no printer, an empty Library; typing (three redacted rows); streaming; a failed source; no results (`ContentUnavailableView.search`); offline (only sites fail, each in its own section).
- **Fixed:** on the `TabView`, the field followed the selection into another tab's bar after Search was closed or left; it now sits on the search tab's own content, and `RootView` ends the search (`isPresented`) when the selection leaves Search.
- **Not yet:** the snapshot step's references.

## The plate and G-code (Phase 2, C3)

### The plate
- **Code:** `App/Sources/Plate/` (`PlateEditorView`, `PlateToolbar`, `PlateToolPaletteView`, `PlateViewControlsView`, `PlateAddMenuView`, `PlateSliceButtonView`, `PlateModeSwitchView`, `PlateEmptyStateView`, `PlateObjectListView`, `PlateClosePrompt`, `PlateZoom`, `PlatePreviews`); ModelViewer's `PlateEditor+Views` (Fit All, the standard views) and `StandardView`; `zoomSource` on `WorkspaceSession`; presented from `RootView.swift`.
- **Built from:** a `fullScreenCover` with its own stack, zooming from `WorkspaceSession.zoomSource` in the root's `plateZoom` namespace; the real `PlateCanvas` full bleed, on Sampo3D's `ViewportView` (its camera and gestures, the same as every 3D view's) drawn by its wgpu renderer; `Button(role: .close)` with ⌘W; the plate's name inline with `.navigationSubtitle` ("2 objects · fits Ender-3 Pro", "Slicing 42%", "Sliced · 1 hr, 12 min", or the objects outside the build volume with a caution symbol); the Inspector toggle and a `.secondaryAction` overflow (Arrange All, View in AR, Help); `GlassToolPalette` (Move, Rotate, Scale) with Lay on Face and Snapping as glass toggles, docked by its grabber, and Lay on Face's bar in its place while a face is picked; `GlassButtonGroup(axis: .vertical)` for Home, Fit All and the View menu; a floating glass ＋ `Menu` (From Library…, Import a Model…, Test Cube); a `CaptureBadge` caution over the canvas when something doesn't fit or has to be chosen first; `.bottomBar` with Undo and Redo (named for VoiceOver: "Undo Lay Flat"), Prepare · Preview once there's G-code, and the slice button in `.prominentButton(.glass)` (Slice, a progress ring with Cancel Slice, Print… or Export…, Slice again after an edit); the empty plate as `ContentUnavailableView` on `.regularMaterial`; the gestures tip inline and the first-slice tip as a popover on Print….
- **Arrangements:** a phone: the canvas whole, the inspector a swipe-dismissable `.inspector` sheet (smallest detent, medium, large; the plate's home view stays above it); a phone on its side: a side panel beside the canvas; medium and wider: `NavigationSplitView` with the object list, the canvas, and the `.inspector` column.
- **Modeled on:** `scene.plate-editor`; `kit.canvas-editor`, `kit.floating-glass-controls`, `kit.slice-summary`.
- **Apple's apps:** Keynote's editor (a glass close circle, the controls grouped in glass over a dark canvas, a floating glass add button at the bottom leading corner); Shortcuts (a floating glass ＋ over the content); Photos' viewer (no tab bar, glass groups at the top and bottom, a two-line title).
- **Rules:** UI-7, UI-15, UI-21, UI-23, UI-33, UI-36, UI-42, UI-44; SWIFTUI-46, SWIFTUI-47, SWIFTUI-48, SWIFTUI-52, SWIFTUI-58, SWIFTUI-59, SWIFTUI-60; forge D-17.
- **Choices within Apple's range:**
  - On a phone the inspector starts closed, so the bottom bar's Slice and Print… are in sight; the Inspector button and Print… open it (the Gallery's scene does the same at compact width).
  - The View menu turns the camera to the standard views and keeps its distance, as the G-code preview's does; a view cube waits for one that drives ModelViewer's camera.
  - The Add menu has no Generators…: generators open from Create, and Make puts the result on a new plate.
- **States:** empty, opening a model, objects, an object selected, laying on a face, objects outside the build volume, a printer, process or filament to choose first (the question over the canvas, and Choose Printer… in place of Slice), slicing, sliced, stale, slice failed, Preview; Save this plate? on closing with unsaved changes, and its failure.
- **Not yet:** Instruments at 120 Hz on a device; the snapshot step's references; Library's rows passing a zoom source (Create's Start From passes one); the phone on its side and the iPad's arrangements checked by hand (on the iPad 13-inch simulator in portrait the object list floats over the canvas's leading controls).

### Inspector and hand-off
- **Code:** `PlateInspectorView`, `PlateSettingsFormView`, `PlateObjectFormView`, `PlateProfilePickerView`, `PlateHandOffView`.
- **Built from:** one `NavigationStack` on the model's `inspectorPath`, titled Plate, no bar on the phone sheet's first page. The first page a `Form`: once sliced, Slice with `SliceSummary`, the stale note and where it was saved, then the G-code check; Print Settings with the saved printer, Printer Profile, Process and Filament as `NavigationLink(value:)` rows, and the common settings as `Picker`s that keep the process's value first; Objects in the compact layouts; Slicer and Printer in a `DisclosureGroup`. An object's page: its name, X and Y as `NumberEntry` in the person's length unit, rotation in degrees, size and scale with Keep Proportions, then Lay Flat, Lay on Face…, Center on Plate, Duplicate and Delete last. The profile lists: an inline `Picker` grouped by vendor, with search. The hand-off: the file and `SliceSummary`, the check, the printer (its `IdentityBadge` as the header; Connecting…, the failure with Try Again) with **Print** filled and alone in its section, pushing Before Printing through `navigationDestination(item:)`; **Upload Only** in a section of its own below, when the printer takes files, with "You'll check the printer before anything starts." under whichever section comes last; then Export G-code (Share…, Save to Files or SD Card…). A stale slice or a failed check blocks them all with its reason.
- **Modeled on:** `scene.plate-editor`'s inspector; `kit.settings-form`, `kit.number-entry`, `kit.slice-summary`.
- **Apple's apps:** Keynote's format inspector (a sheet over the canvas on iPhone, a column on iPad, pages pushed inside it).
- **Rules:** UI-15, UI-23, UI-42; SWIFTUI-41, SWIFTUI-58, SWIFTUI-62; forge D-17, D-39.
- **Choices within Apple's range:** layer height, infill and supports stay pickers, since their first choice is "the process's value", which `NumberEntry` can't show.

### Preview
- **Code:** `PlatePreviewView`, `GCode/GCodeLayerControlsView`.
- **Built from:** SlicerKit's `GCodePreview` with its own controls hidden, driven through its bindings by the shared scrubber (`LayerScrubber`, ticked where the tool changes, "Layer 128 · 25.6 mm", and a Moves toggle that scrubs the top layer's moves, "Move 412 of 900"); the palette, view controls and Add menu hide; the bottom bar's switch says Preview.
- **Modeled on:** `kit.layer-scrubber`.
- **Not yet:** one canvas for both modes (when Sampo3D's renderer draws G-code in the plate).

### G-code viewer
- **Code:** `GCode/GCodeViewerView`, `GCodeColorKeyView`, `GCodeLoadState`, and the shared scrubber; presented from `RootView.swift`.
- **Built from:** a dark `fullScreenCover` with its own stack: `Button(role: .close)`, the file's name with "time · filament" from `GCodeFacts` as the subtitle; Color By (a `Menu` with an inline `Picker` of the preview's colorings) and Key (`GCodeColorKeyView` in a popover, a sheet on iPhone) in one trailing group; the overflow (`ToolbarOverflowMenu`, since a `.secondaryAction` group drops section titles) with Travel Moves, Show Layer Alone and Share…; "Layer 120 of 340" on an `InstructionCapsule` under the bar, rolling its digits; the scrubber at the bottom; **Print…** in `.prominentButton(.glass)` pushing Before Printing when the selected printer is connected and can print, else **Export…** (Share…, Save to Files or SD Card…). Both menus' Share… sits under a section title that says which printer the file was made for.
- **Modeled on:** `kit.layer-scrubber`; `kit.live-camera`'s reader chrome.
- **Apple's apps:** Books' reader (a glass close and one glass group of tools, a page count in a capsule under it, the content full bleed, a scrubber at the bottom); Photos' viewer.
- **Rules:** UI-7, UI-33, UI-42, UI-44; SWIFTUI-46, SWIFTUI-52, SWIFTUI-59, SWIFTUI-83, SWIFTUI-85; forge D-17.
- **Choices within Apple's range:** at accessibility sizes Color By and Key move into the overflow; a Library file is shared as a copy, since its folder's access closes after reading.
- **States:** reading; loaded; can't show it (Try Again); no toolpath and no Metal (the preview's own messages); a Library file or one another app handed over.
- **Kit gaps:** `LayerScrubber` has no lower bound (Show Layer Alone sets it from the overflow) and no key (`GCodeColorKeyView` is the app's; the measured colorings show Low to High, since the preview's ranges aren't public).

## Create (Phase 2, C1)

### Create home
- **Code:** `App/Sources/Create/Home/` (`CreateHomeView`, `CreateFlow`, `CreateRoute`, `CreateCameraRequest`, `CameraHeroCardView`, `CameraHeroArtView`, `GeneratorShelfView`, `GeneratorShelfItem`, `GeneratorShelfSource`, `OpenGeneratorAction`, `CreateStartFromView`, `CreateContinueView`, `DraftRowView`, `CreatePlatesListView`, `CreateHomePreviews`); its tab in `RootView.swift`.
- **Built from:**
  - **The page:** a `ScrollView` on the grouped background with a large "Create" and Settings as a glass circle last; its own `NavigationStack` on `CreateFlow.path`.
  - **The camera hero:** a `GroupBox` in `.card()`, the kit's still `CaptureFeed` under a locked `GuideFrame`, the title in `.title2.bold()` and a line, then Measure a Part (`.actionButton(.primary)`) and Scan an Object (`.secondary`) in a `ViewThatFits`, each a `.zoomSource` of the camera cover.
  - **Generators:** `SectionHeader` with its line over a `Shelf` (two across and peeking; three on iPad; one at the accessibility sizes) of `.buttonStyle(.card)` tiles: Describe It, Make a Part, then each built generator from `GeneratorShelfSource` (in the app, `BuiltGenerators.core`: Sampo3D's manifest list), shown only when `openGenerator` is set, which the home sets to open the generator's editor (below).
  - **Start From:** a `RowsCard` of two `.linkRow` rows, New Plate and Import a Model, with Test Cube in their context menus; each row is the plate cover's zoom source.
  - **Continue:** only when there's something: the draft as a `MediaRow` (its last photo or `GeneratedArt`, "3 sizes", "2 photos"), then up to three plates in progress as Library's `LibraryPlateRowView`, Discard in their menus with a confirmation; See All pushes every plate in progress as a `List` with a Discard swipe.
  - **The iPad sidebar:** a Create section with a Plates row (`RootView.Section.createPlates`), which opens the same list as the root of its own stack; there's no Camera row (UI-5).
  - **Describe It:** a sheet at the medium and large detents with its grabber, an X and the confirm check (Make It); a `Form` with the multi-line field, the starters as `.chip` toggles in a `FlowLayout`, the provider with `AIMark` in the footer, and `AIAssistanceMenu`.
- **Modeled on:** Create's page in `scene.shell`; `kit.card`, `kit.card-sizes`, `kit.shelf`, `kit.shelves-and-headers`, `kit.tile-to-page`, `kit.rich-rows`.
- **Apple's apps:**
  - **Fitness:** Summary's large title over a full-width first card with a filled action, then smaller cards.
  - **App Store:** Today's one big card first, with a large headline and a line under it.
  - **Pages:** Insert's shapes, a generate pill with a purple sparkle above a grid of solid tiles; the templates' bold section titles over thumbnails in their own colors; the format sheet, partial height with a centered title and its close.
  - **Clips:** projects as thumbnails with a name and a date.
- **Rules:** UI-7, UI-21, UI-23, UI-28, UI-36, UI-44, UI-50, UI-51; SWIFTUI-25, SWIFTUI-29, SWIFTUI-36, SWIFTUI-41, SWIFTUI-52, SWIFTUI-55, SWIFTUI-59.
- **Choices within Apple's range:**
  - The shelf's tiles are the app's own (art, a name and a two-line summary): `ModelCard` cuts its second line to one, which cut Describe It's.
  - Until AI can pick a generator, Describe It's line says AI suggests the sizes, since it fills Make a Part.
  - Start From has a plain section title, like Continue and Generators.
  - On iPad the hero and the shelf sit side by side; at the accessibility sizes they stack, and the hero's art takes a third of the width.
- **States:** first visit (no Continue); a draft; plates in progress; AI off (Describe It dimmed, saying "Turn on AI in Settings › AI"); no generators (Describe It and Make a Part only); saved (Saved to Library); an error; Open Create on the Camera (the camera opens on arrival, once per launch, without a zoom).
- **Not yet:** the snapshot step's references. The camera cover is C2's (below).

### Typing page
- **Code:** `App/Sources/Create/Typing/` (`TypingFormView`, `PartPickerView`, `DimensionEntryRowView`, `TypingActionsView`, `TypingPreviews`).
- **Built from:** a grouped `Form` at a readable width (700 points, centered), titled "New Part" or the description's first words, inline, with *From Library* as the subtitle of a draft continued from there; Camera (title and icon) and ＋ (New Plate, Import a Model, Test Cube) in the bar. The description with the starter chips while it's empty and "Measure it with the camera" in its footer; Make It As as a `.navigationLink` `Picker` of Make a Part's four shapes (each one of Sampo3D's generators: Spacer, Round Holder, Box with Lid, Block, built by `Generators.build`; `PartShape`, `PartPlan`) (the description's match chosen until the person picks), with the shape's line as its footer; Dimensions That Matter as `LabeledContent` rows with the source badge under the name and a text field in the person's length unit, "—" when empty (its text, not `TextField(value:format:)`, which hands its number over only once the field lets go of it), Keep and Clear while AI's values wait; Suggest Values with `AIMark` and the AI menu; the photos. `.stickyBar(.bottom)` holds Make It (filled, full width, "Making…" while it builds), what it still needs, and Save Draft.
- **Modeled on:** `kit.number-entry`, `kit.chip-toggle`, `kit.settings-form`, `native.form-sheets`.
- **Apple's apps:** Pages' format sheet (a value row that pushes its choices, a stepper beside its value); Settings' one grouped column on iPad.
- **Rules:** UI-17, UI-23, UI-24, UI-28, UI-42, UI-44; SWIFTUI-52, SWIFTUI-62.
- **Choices within Apple's range:** every size is a text field, since `NumberEntry` can't be empty or carry the source badge; a phone on its side puts Make It and Save Draft side by side.
- **States:** empty; described; sizes part-way (the line under Make It); ready; reviewing AI's values; making; saving (the form, Camera and ＋ dimmed); couldn't save (an alert, with Save as New Project when a continued draft's own project changed or is gone); a draft from Library; a Scan draft (its prompt and line, no picker); AI off, Help, Lead.

### Generators
- **Code:** `App/Sources/Create/Generators/` (`GeneratorEditorView`, `GeneratorEditorModel`, `GeneratorForm`, `GeneratorField`, `GeneratorFieldRowView`, `GeneratorFontPickerView`, `GeneratorFindingRowView`, `GeneratorFindingMessage`, `GeneratorMaker`, `GeneratorEditorPreviews`); `BuiltGenerators.core` in `Home/GeneratorShelfSource.swift`; the cover and `openGenerator` in `CreateHomeView` and `CreateFlow`. The generators are Sampo3D's (`Sampo3DGeometry`, forge D-61): Spacer, Round Holder, Box with Lid, Block, Basic Shape, Name Keychain and Name Plate today.
- **Built from:**
  - **The cover:** a `fullScreenCover` on `CreateFlow.generator` with its own `NavigationStack`, from a shelf tile or the typing page's Make It As; the generator's name as an inline title, X leading (`Button(role: .close)`), and Make where the check goes (`Button(role: .confirm)`), gray until the values check out and "Making…" with a spinner while it builds and saves.
  - **The form:** a grouped `Form` built from the manifest and nothing else: one `Section` per `form.groups` entry, in order, with the settings that name it (required ones first, then by id, and a setting shown only for another's value right after that one, since the manifest gives no order); text as a `LabeledContent` field, numbers as the kit's `NumberEntry` (lengths in the person's unit, kept in millimeters and on the manifest's step; at the accessibility sizes the title, a field the row's width and the stepper under it, one under another, since `NumberEntry`'s field grows with a long title past a phone's width), choices as a menu `Picker` with the manifest's titles (a `.navigationLink` one at the accessibility sizes, where a menu cuts a long choice short), the font as a `.navigationLink` `Picker` of Sampo3D's bundled fonts in their groups, Booleans as a `Toggle`; `x-visible-when` hides a setting, and advanced groups collapse under More.
  - **Size and findings:** the first row is the size of what the values make ("82 × 24 × 3.6 mm", in the person's unit), from a build kept for the values as they stand; every change checks and builds again after a short pause, cancelling the one it replaces. The core's findings are rows under the setting they name (errors in red stop Make; warnings, such as thin strokes or a part bigger than the bed, don't), in the app's own words from `GeneratorFindingMessage`; findings about no shown setting go last.
  - **Make:** the build is saved as a new project, with `v1/<name>.stl` and the run beside it (`generator.json`, forge `spec/generator-run.schema.json`), named from the manifest's output ("Mia Keychain"), and goes on a new plate once the cover has gone, one plate object per part (a box and its lid side by side), as Make a Part's result does. The draft in Create stays as it is.
- **Modeled on:** `kit.number-entry`, `kit.settings-form`, `native.form-sheets`.
- **Apple's apps:** Pages' format sheet (value rows that push their choices, steppers beside their values); Shortcuts' action editor (a form built from what the action declares).
- **Rules:** UI-7, UI-16, UI-17, UI-20, UI-22, UI-23; SWIFTUI-45, SWIFTUI-52, SWIFTUI-59, SWIFTUI-61, SWIFTUI-62.
- **Choices within Apple's range:** Make says Make rather than drawing the check, so the cover says what it does; the shelf's tiles draw `GeneratedArt` seeded by the generator's id until manifests ship renders; a setting kind the form can't show yet (an image, a color, a printer axis) isn't drawn, and the core applies its default.
- **States:** checking; ready (the size, Make on); values the core refuses (the finding under its setting, Make gray); a warning (Make on); making; Make failed (an alert, the values kept); inches.

### The Create setting
- **Code:** `App/Sources/Settings/SettingsCreateSection.swift`, `App/Sources/System/Preferences+Create.swift`.
- **Built from:** a `Section` titled Create with Open Create on the Camera as a `Toggle` and a footer saying what it does; off by default.

### Icons
| Thing | Icon |
|---|---|
| The camera hero | drawn art: the kit's still `CaptureFeed` under a locked `GuideFrame`; never a live feed |
| Measure a Part, Scan an Object | `camera.viewfinder`, `view.3d` |
| Describe It | `sparkles` on a purple wash with `AIMark`: the only sparkles on the page |
| Make a Part | `GeneratedArt` (3D modeling) |
| Generators | the manifest's render, else its `GeneratedArt`; never `wand.and.stars` |
| New Plate, Import a Model, Test Cube | `square.dashed`, `square.and.arrow.down`, `cube`, tinted |
| The draft | its last photo, else `GeneratedArt` |
| Plates in progress | `KeptPlates.thumbnail(for:)` |
| Section headers | none |

## The camera and scan (Phase 2, C2)

### Camera
- **Code:** `App/Sources/Create/Camera/` (`CameraScreenView`, `CameraController`, `CameraCoaching`, `CameraTopBarView`, `CameraToolTrayView`, `CameraBottomRowView`, `CameraModeSwitchView`, `CameraThumbnailView`, `CameraSideLayoutView`, `CameraFullScreenView`, `CameraUnavailableView`, `LensPickerView`, `MeasuringReadoutView`, `CapturePanelView`, `CameraPreviews`); presented by `CreateHomeView.camera(_:)`; `OpenCameraIntent`, `AppRouter.createCamera` and `forge://create/camera`.
- **Built from:**
  - **The cover:** a full-screen cover with its own `NavigationStack`, zooming out of the hero button that opened it (none on arrival or from the Action button), `.captureSurface()` and the dark scheme on the cover only; the tab bar and the print bar hide.
  - **The feed:** CaptureKit's `CameraPreview` (the kit's `CameraPlaceholder` in previews), `MediaScrim`s top and bottom, Part's `ObjectInFocusLayer` with Use, `CaptureFocusMark` where a tap focused ("AE/AF Lock" when held), the kit's `Reticle(.target)` while measuring, the black engine-swap fade and the white photo flash; `swipesBetweenModes` for Part · Scan.
  - **Top:** `CaptureTopBar`: the X (`Button(role: .close)`) and `CaptureBadge`s (LiDAR or Camera, Macro in the accent, Warm Phone or Low Battery in caution); Full Screen, Make It (`.prominentButton(.glass)` once the part is ready) or Save Draft, and `CaptureMoreMenu` (Details, Guide Me, AI's level) in one `GlassEffectContainer`. Measuring: Undo leading, Done prominent.
  - **Coaching:** one `CoachingCapsule` from `CameraCoaching`, replaced with a blur per hint.
  - **Over the tray:** Scan's `LensPickerView` (glass circles, the chosen one in the accent) and its line on an `InstructionCapsule` with Build Model; while measuring, `MeasuringReadoutView`; while typing, the prompt chips; the describe field (`DescribeBar`, unchanged).
  - **Tray:** `CaptureToolTray` with `CaptureShutter` (a **+** while measuring): Import (held: Import a Model, New Plate, Test Cube) and Measure (a `Toggle`) before it; Enter a Size and Guide Me, or Photos (held: From Photos, From Files) and Walk Around, after it.
  - **Bottom row:** `LastCaptureButton` (opens the panel at the photos), `FloatingModeSwitch` Part · Scan, Type as a glass circle.
  - **Panel:** `CapturePanelView`, a grouped `Form` titled with the description or "New Part": the description with `.chip` starters, the goal's section, Dimensions (`DimensionEntryRowView` rows, Enter a Size), Photos, AI. An `.inspector` column on expanded and large windows, a plain sheet at the medium and large detents on compact ones, with its X.
- **Modeled on:** `scene.capture`; `kit.capture-screen`, `kit.capture-states`, `kit.capture-top-bar`, `kit.capture-coaching`, `kit.capture-focus-exposure`, `kit.capture-badges`, `kit.capture-shutter`, `kit.capture-tool-tray`, `kit.capture-hidden-menus`, `kit.floating-mode-switch`.
- **Apple's apps:**
  - **Camera:** the viewfinder's zoom stops as dark circles low on the feed with the chosen one marked; the big white shutter between round glass tools; the row under it with the last photo, the mode capsule and a round button; quiet glyph-only status at the top.
  - **Magnifier:** labeled round buttons around a ring shutter over a dark feed.
  - **Measure:** one instruction at a time and the last reading kept in view.
- **Rules:** UI-7, UI-23, UI-26, UI-33, UI-36, UI-42, UI-44, UI-48; SWIFTUI-1, SWIFTUI-52, SWIFTUI-58, SWIFTUI-59.
- **Choices within Apple's range:**
  - The camera's chrome grows with the text up to the first accessibility size and holds there, as Camera's does, so the feed stays in view; glyph-only controls show their names large on a long press.
  - Held choices (Import, Photos, Add Photos) are a context menu on the tool's button, since the kit's tray styles buttons and toggles, not menus.
  - The panel stays a plain sheet at compact width (forge-ios#122 not re-tested on a device).
  - The depth badge says LiDAR or Camera without a figure: the camera gives no live tolerance.
- **States:** starting; no camera (Simulator); access off (Open Settings and the privacy line); Part with and without LiDAR; Scan with lenses and Macro; measuring (first point, second, no depth, the last reading, too rough); typing; panel open; full screen; on its side; warm phone, low battery; a notice; Object Capture running; an error; Saved to Library.
- **Not yet (Alex's device pass):** the live feed and its fade-in; LiDAR measuring and the depth overlay with Use; Scan's lenses, Macro and auto-macro; tap to focus and hold to lock; Camera Control's click and slides inside the cover; Object Capture and its X; photo flash and haptic; the cover's zoom from each hero button on a device; the Action button running Open the Camera; Instruments (the frame rate, open to first frame); the snapshot step's references.

### Scan flow and Build Model
- **Code:** `App/Sources/Create/Scan/` (`ScanFlowView`, `ScanFlowState`, `View+ScanFlow`, `ScanBuildView`, `ScanReviewPageView`, `ScanChoicesFormView`, `ScanPreviews+Kit`); `ObjectCaptureFlow`'s X.
- **Built from:** covers one at a time, in order (Object Capture, then Build Model; Walk Around Instead starts Object Capture with its images alone; Add Photos goes back to the camera on Scan, at Photos or Files; Use puts the model on the plate once the covers have gone), hosted by the camera and, for the typing page's Make It, by the home. Build Model is a dark cover with its X: the review (`ScanReviewLayout`'s stage over a card, or beside it on wide windows and on its side; `PlacedCamerasView`; the kit's `CoverageRing` with thin sides dashed; the headline, advice and LiDAR size; Build Model filled, Another Pass or Scan the Bottom, Add Photos held for Photos or Files; More: Ask My Mac for Full Detail, Walk Around Instead), then the build's progress with Stop, then the side view over `ScanChoicesFormView` (Flat Base with its cut slider, Match or Enter a Size along an axis, the mesh, the Mac) with Use This Model (`.prominentButton(.glass)`).
- **Modeled on:** `scene.capture`; `kit.capture-coaching` (Object Capture's own view, never our coaching over it).
- **Apple's apps:** Object Capture's own review between passes; Settings-style grouped forms for the choices.
- **Rules:** UI-7, UI-23, UI-42; SWIFTUI-52.
- **States:** review (placing the cameras, placed, not checked, every side covered, thin sides); building (stage, time left); making it printable; failed (Walk Around Instead or Try Again, Ask My Mac Instead); ready; saving; this device can't build (the Mac builds it).
- **Not yet:** Object Capture and on-device building need a device (Alex's pass).

## App-wide (Phase 2, P2.4)

### Words and String Catalogs
- **Code:** `App/Resources/Strings/` (`Create`, `Discover`, `Library`, `Plate`, `Search` and `Shared`, one String Catalog per table the screens name), filled by Xcode from the source (`SWIFT_EMIT_LOC_STRINGS` in `Config/Base.xcconfig`); `App/Tests/GlossaryLintTests.swift`; the Help page "Words in Thingforge" (`App/Resources/Help/words.md`).
- **Rules:** SWIFT-7 (Discover's destinations take Library's store, the sites and the sources request from `RootView`), SWIFT-8, UI-29; forge `docs/plans/done/ui-overhaul/04-words.md` for the glossary and its banned words.
- **The lint:** every screen's string literals (`App/Sources` and every extension's sources, `Extensions/`), outside comments, previews, translators' comments, accessibility ids, symbol names and path components, checked for Workspace, Save for Later, Keep (a plate), Send to printer, "Prints" for files, Machine, Capture (except Object Capture), Forge, Open on the Plate, Add to Library and Make a Model. Its allowlist holds the license's "Sell Prints" and the printer history's "No Prints Yet", where a print is a job.
- **Words fixed with the switch-on** ([#428](https://github.com/h3ckman/forge-ios/issues/428)): the Printer tab's Send G-code card says Upload Only for the upload that doesn't start the print; Object Capture's review says Build Model and "Building the model takes a few minutes"; the walk-around starts with Start Scanning; a printer's build volume section is titled Build Volume; an untitled draft's project is named Scan or Part with its date; the welcome's Print row reads "Slice on this device, then print it or save the G-code." Discover keeps Save and Saved (Alex, 2026-12-23). Its extensions' own catalogs: below.

### The shell
- **Code:** `App/Sources/RootView.swift`; `App/Sources/Shell/` (`AppLink`, `AppStores`, `RootView+StoredTab`, `ShellAccessoryView`); `System/AppRouter.swift` (the links' requests); Library's root reads `AppRouter.libraryLink`, Settings takes a starting page (`AppSettingsView(startingRoute:)`); `ForgeApp` gathers `AppStores` once.
- **Built from:** the sidebar-adaptable `TabView`; the selected tab in `@SceneStorage("shell.tab")` (`Section.storageKey`), restored once at launch unless a link already chose a tab, a sidebar row falling back to its tab at compact width or when its folder or printer has gone; the sidebar's section titles and Create's Plates row from the Shared table; Discover's stack on a path a `forge://model` link pushes onto; the tab bar's accessory as `ShellAccessoryView` (the print, and demo mode's capsule and Exit).
- **Links:** `forge://printer[/<id>]`, `forge://projects`, `forge://create/camera`, `forge://library/project/<location id>/<path>`, `forge://library/folder/<location id>[/<path>]`, `forge://library/file/<location id>/<path>`, `forge://model/<source>/<key>`, `forge://settings[/<page>]` (printers, notifications, ai, ai-advanced, discover-sources, hidden, help, problem-reports, performance, licenses). `AppLink` reads them and returns nil for anything unknown or malformed (a bad id, no path, `..`, no key).
- **Modeled on:** `scene.shell` (the tabs, Settings from each root); `kit.accessory-status` for the accessory.
- **Apple's apps:** Music: one bottom accessory that keeps its place and shrinks inline beside the minimized bar; Settings and Files open at the page a link names.
- **Rules:** SWIFTUI-8 (per-window state), SWIFTUI-41 (links push values), SWIFT-7 (no `.shared` in `RootView`: one `AppStores`, with a default so tests and previews compile unchanged), SWIFT-9 (ids).
- **Choices within Apple's range:** a link whose model can't be fetched says so in an alert, with Discover left showing; a link into a location Library doesn't read opens nothing.
- **States:** first launch (Discover); a kept tab; a kept sidebar row on iPad, or its tab on iPhone; each link's page; a model link that failed.
- **Not yet:** each tab's own stack path in `@SceneStorage` (only the tab is kept); the iPad sidebar's picture (the test host is an iPhone).

### Demo mode
- **Code:** `App/Sources/Demo/` (`DemoMode`, `DemoContent+Rebuilt`, `DemoPrinter`); `Shell/ShellAccessoryView`; `Printer/Dashboard/PrinterExportOnlyView` (Try Demo Mode); `RootView` (the label's rule and Create's demo draft); `App/Tests/OverhaulShellSnapshotTests.swift`.
- **Built from:** a "Demo" `Label` in `CapsuleLabelStyle(.accent, size: .small)` leading the tab bar's accessory, the print beside it while there's one (the kit's `AccessoryStatus` with the printer and how far along, as the status reads inline: the full status, with Pause, has no room beside the capsule and Exit), and Exit trailing, which asks in a `confirmationDialog` (Exit Demo Mode) before turning it off; inline beside the minimized bar, only the capsule and Exit. The empty Printer tab's `ContentUnavailableView` adds Try Demo Mode while demo mode is off; the welcome's entry stays.
- **Sample content:** a print history in the simulated printer (`.jobHistory`: two finished prints and one stopped), a scan project ("Cabinet Knob": `captures/<time>/capture.json` with the goal Scan, and `v1/Cabinet Knob.stl`), and a draft for Create's Continue (a `CreateFlow` `RootView` swaps in while demo mode is on). The scan has its own marker beside the samples, so the original samples and their version are untouched.
- **Modeled on:** `kit.accessory-status`; `kit.capsule-label`.
- **Apple's apps:** Music's mini player for the accessory; Photos' and Mail's confirmation sheets before leaving a mode.
- **Rules:** UI-6 (the accessory), UI-21 (asking before Exit), UI-42 (the capsule says Demo in words), UI-44 (it stops growing at the largest non-accessibility size and shows the large-content viewer); SWIFT-9 (`shell.demo-label`, `shell.demo-exit`, `printer.export.demo`).
- **Choices within Apple's range:** the label is hidden when demo mode came from the launch argument (UI tests and the store screenshots), so App Store pictures never show it.
- **States:** demo on with a print (capsule, print, Exit); demo on without one, or on Printer (capsule and Exit); inline; Exit's question; demo off (no label; Try Demo Mode on the empty Printer tab).
- **Not yet:** the webcam clip, logs for Printer Health, a project with versions and photos, and Discover's offline feed (forge `docs/plans/done/ui-overhaul/11-demo.md`). Spotlight in demo mode: *Intents and Spotlight*, below.

### Share extension
- **Code:** `Extensions/Share/Sources/` (`ShareViewController`, `ShareModel` and `SharedTypes` in `ShareViewController.swift`; `ShareView`; `Share.xcstrings`); the `ForgeShare` target links ForgeUI.
- **Built from:** a task sheet in its own `NavigationStack`: "Save to Thingforge" inline and centered, `Button(role: .close)` leading, `Button(role: .confirm)` ("Add") trailing, gray until the destination is valid; a grouped `Form` with the files (or the link with its footer), Add To's `Picker` (New Project or an existing project) and the new project's name, and the footer saying the originals stay. Collecting is a `ProgressView`; saved and failed are `ContentUnavailableView`s, saved with Done as `.actionButton(.primary)`. The accent and the prominent fill come from `Tokens.Color.accent` and `accentFill`, set once at the extension's root (it has no asset catalog), and UIKit's chrome takes the same accent from the hosting view's `tintColor`.
- **Modeled on:** `native.form-sheets`; `kit.action-button`.
- **Apple's apps:** Notes' and Reminders' share sheets: an inline title, a close X and a check, a grouped form for where it goes.
- **Rules:** UI-16 (the task sheet's bar), UI-17 (the check fills once valid), UI-22, UI-23 (one filled Done, no glass in content), UI-29, UI-31, UI-33; SWIFT-8.
- **Choices within Apple's range:** the X and the check in place of Cancel and Add's text (Add is the check's VoiceOver label).
- **States:** collecting; ready with files; ready with a link; saving; saved; failed (no shared folder in this build, nothing it takes, a copy or download error).
- **Not yet:** its snapshot references, and a picture of it in Files' or Safari's share sheet on a device.

### Quick Look preview
- **Code:** `Extensions/Preview/Sources/` (`PreviewViewController`, `Preview.xcstrings`); `Extensions/Shared/` (`ForgeGCodePalette`, `GCodeFacts`, `GCodeThumbnail`).
- **Built from:** the model (ModelViewerWGPU's `ModelView`: Sampo3D's viewport and wgpu renderer, on the canvas's dark gray) or the G-code (`GCodePreview`, dark palette) full bleed, with the facts over it on glass (`Tokens.Spacing`, `Tokens.Radius.xl`); G-code too big to draw shows its embedded picture or `printer.filled.and.paper` in `.largeTitle` at the large image scale, and its size in words.
- **Rules:** UI-29, UI-33 (the facts are a readout over the canvas), UI-35 (text styles only: no fixed size).
- **States:** a model (one object, several); G-code drawn; G-code too big, with and without its picture.
- **Not yet:** `GCodeFacts`' lines in a catalog of their own (shared with the thumbnail extension).

### Intents and Spotlight
- **Code:** `App/Sources/Intents/` (`Entities`, `ProjectIndex`, `ProjectThumbnails`, `ProjectRoute`, `OpenProjectIntent` in `PrinterIntents.swift`); `App/Tests/SpotlightIndexTests.swift`.
- **Built from:** `ProjectEntity`'s display representation and Spotlight attributes carry the project's cover (`LibraryItem.coverFile`) drawn by Library's `LibraryThumbnails` at 64 points, four at a time, a folder symbol when there's none. Open Project, from Shortcuts or a Spotlight result, takes `forge://library/project/<location id>/<path>` through `AppRouter.open(_:library:projects:)`.
- **Demo mode:** Spotlight holds nothing from it: no sample projects, never the simulated printer. Turning demo mode on takes every project entity out (Library shows only the samples) and keeps the person's printers; turning it off reads Library again and indexes its projects. `ProjectIndex` follows `DemoMode.isOn` from launch.
- **Rules:** SWIFT-7 (the stores passed in, with the shared ones only at the intent's edge), SWIFT-9.
- **Choices within Apple's range:** a project whose folder isn't in Library's locations fails Open Project with a sentence rather than opening an empty page, as a link into a location Library doesn't read opens nothing.
- **States:** a project with a cover, without one; demo mode on, off; a folder no longer in Library.
- **Not yet:** checking the thumbnails in Spotlight and Shortcuts on a device.
