# The UI overhaul's Phase 1: the core flows in pictures

_2026-12-18 ([h3ckman/forge-ios#375](https://github.com/h3ckman/forge-ios/issues/375), part of [h3ckman/forge#212](https://github.com/h3ckman/forge/issues/212)). Frozen report: not updated after it merges. What each screen is built from is in the kept-current [`docs/ui/screens.md`](../ui/screens.md)._

## What was taken
- **22 snapshot references**, one per core view, committed beside their suites: `App/Tests/OverhaulPrinterSnapshotTests.swift` (13) and `App/Tests/OverhaulFrameSnapshotTests.swift` (9), both skipped in the `Unit` plan like every snapshot suite. Each is drawn on the iPhone 18 Pro Max simulator (iOS 27.2) in the compact window, Light, from the sample data of the screen's previews; the exceptions are named on the sheet.
- **6 live shots** of the running app on the same simulator in demo mode, with `-overhaul.rebuilt YES` and one with it off: what a snapshot can't show (the tab bar, the print bar, Settings as a sheet, the first launch). They stay local, in `thingforge-captures/overhaul-phase-1/` beside the repos.
- **Branch:** `feat/overhaul-pictures`, cut from `feat/overhaul-frame` at `8e02e3a0`.

## The printer
![The Printer tab, setup, the preflight, Printer Health, the Live Activity and Siri](2026-12-18-overhaul-phase-1/printer.jpg)

| Picture | Screen |
|---|---|
| `dashboard-printing` at compact, AX3 and iPad (expanded) | [Printer dashboard](../ui/screens.md#printer-dashboard), [Status hero](../ui/screens.md#status-hero), [Temperatures card and sheet](../ui/screens.md#temperatures-card-and-sheet) |
| `dashboard-none` | [Send G-code and export only](../ui/screens.md#send-g-code-and-export-only) |
| `temperature-sheet` | [Temperatures card and sheet](../ui/screens.md#temperatures-card-and-sheet) |
| `printers` | [Printers](../ui/screens.md#printers) |
| `add-printer` | [Add Printer](../ui/screens.md#add-printer) |
| `printer-settings` | [Printer Settings](../ui/screens.md#printer-settings) |
| `preflight-ready` | [Before Printing](../ui/screens.md#before-printing-the-preflight) |
| `health` | [Printer Health](../ui/screens.md#printer-health) |
| `lock-screen` (Dark) | [Live Activity: Lock Screen](../ui/screens.md#live-activity-lock-screen) |
| `island-expanded` (Dark) | [Live Activity: Dynamic Island](../ui/screens.md#live-activity-dynamic-island) |
| `siri-status` | [Siri: printer snippets](../ui/screens.md#siri-printer-snippets) |

## The frame, and the live shots
![Settings, Notifications, the welcome, What's New, the primer, Help Pages, Problem Reports, then the live shots](2026-12-18-overhaul-phase-1/frame-and-live.jpg)

| Picture | Screen |
|---|---|
| `settings` at compact and AX3 | [Settings](../ui/screens.md#settings) |
| `notifications` | [Notifications](../ui/screens.md#notifications) |
| `welcome-reduce-motion`, `welcome` at AX3 | [Welcome](../ui/screens.md#welcome) |
| `whats-new`, `notification-primer` | [What's New and the notification primer](../ui/screens.md#whats-new-and-the-notification-primer) |
| `help-pages` | [Help Pages and a help page](../ui/screens.md#help-pages-and-a-help-page) |
| `problem-reports` | [Problem Reports](../ui/screens.md#problem-reports) |
| `live-00` to `live-05` | the welcome on a fresh launch; the Printer tab in the tab bar; the print bar over Discover, then tapped open; Settings from the toolbar; the Printer tab with the switch off |

## Before and after
The last two live shots on the sheet are the same Printer tab, same simulated print, a minute apart. Before (switch off): a plain title, a status row, a progress card, a temperatures list, Pause and Cancel in a card of their own, and Send G-code. After (switch on): the printer's own hero and badge, its name and live status under it, the title menu and the Emergency Stop in the bar, the ring and the heaters in one status hero, Pause filled and Stop Print beside it, and the temperature chart, camera, health and last-job cards in a second column on iPad.

## What only a device shows
- **The Lock Screen and the Dynamic Island:** WidgetKit draws neither in a test. The Lock Screen picture is the real `PrintActivityLockScreenView` on a plain backdrop; the island picture lays out the expanded island's regions from the same pieces as `PrintActivityWidget.kitIsland`, on a black capsule. Compact, minimal and the real island's cut-out need a device.
- **Siri:** the picture is the real snippet view on a material; Siri's own platter, its spoken dialog and the confirmation flow need a device.
- **The live camera:** the demo printer has no camera, and the preflight's bed still is a drawn picture. The camera card, its zoom into the live view and a real still need a printer with a webcam.

## What the pictures showed
1. **The app's tint is iOS blue in the running app**, outside sheets and covers: Discover's See All, Settings' pickers and checkmark, the selected tab, and the old Printer tab (`live-02` to `live-05`). The welcome's cover is orange, and so is every snapshot, which tints its window with the AccentColor (`AppSnapshot`, forge-ios#358). The root window isn't tinted in the app, with the switch on or off.
2. **The print bar hides on the Printer tab**, so "the Printer tab with the print bar showing" can't be taken: `live-02` has no bar, and `live-03a` shows it over Discover instead.
3. **A hard edge under the bar over the dashboard's hero:** the hero's top band stops at the navigation bar's bottom edge, in the snapshots and the live shots alike (`PrinterDashboardView`, the hero under the inline title).
4. **Settings at AX3** hyphenates Notifications ("Notifica-tions") and puts the Printers count on a line of its own (`AppSettingsView`, `SettingsTileLabel`); the AX5 breaks the baseline listed for Settings show at AX3 already.
5. **The welcome at AX3** keeps its hero mark full size, so only the first feature shows above Continue (the kit's `WelcomeScreen`, frozen).
6. **Help page titles are sentence case** ("Getting started", "Your library") in a list whose section headers are Title Case: the page titles come from the help pages' own headings.

## Known gaps
The kit defects `screens.md` already lists, all visible here: `StatusHero`'s chips cramp at accessibility sizes (the dashboard moves them into a rows card); `MetricStrip` clips the Fan dial's label to "F…" in the iPad's half column (`dashboard-printing-expanded`); `CameraTile` clips its name and age at accessibility sizes; `PersonalTouchEditor` returns its photo as an `Image`; the welcome's hero stays full size at iPhone landscape.
