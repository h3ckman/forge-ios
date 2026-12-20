# Navigation

_Status: built as described below, from the navigation rework ([`plans/done/navigation-rework.md`](../plans/done/navigation-rework.md)): the tab bar, the current-print bar and the iPad sidebar ([#137](https://github.com/h3ckman/forge-ios/issues/137)); since 2026-12-15 the tab bar is the Gallery's (Search in its own circle, the bar shrinking, the print bar inline; forge-ios [#244](https://github.com/h3ckman/forge-ios/issues/244), PR [#248](https://github.com/h3ckman/forge-ios/pull/248)); the `forge://` links and the rebuilt shell added 2026-12-20 ([#375](https://github.com/h3ckman/forge-ios/issues/375)). Screens and flows: [`app/overview.md`](overview.md). Shared plan in the `forge` repo: `docs/ui-design.md` (layout classes, the Workspace), `docs/platforms.md` (what Android and the web share). This page is the app's own summary; when they disagree, update both in the same change._

## Principle: use what you want (D-36)
Every tab works without the others being set up. Discover, Create, and Projects need no printer; slicing with no printer connected uses a printer profile and ends in Save or Share instead of Print; the Printer tab needs no projects folder. First run asks "What would you like to do?" (Find a model · Scan something · Slice a file · Connect a printer · Set up everything) and goes straight there. A tab whose setup is missing shows what it does and one button to set it up, never an error.

## Top level

```
iPhone (compact)                                   iPad (medium and wider), on Library
┌──────────────────────────────┐                   ┌────────────┬────────────────────────────┐
│ Discover                 ⚙︎   │                   │ Discover   │                            │
│                              │                   │ Create     │                            │
│  Featured · Originals · Saved│                   │ Library    │   selected tab's content   │
│                              │                   │ Printer    │                            │
│                              │                   │ Search     │                            │
│                              │                   │ Library    │                            │
│                              │                   │  Models …  │                            │
│                              │                   │ Folders    │                            │
│ ┌──────────────────────────┐ │                   │  Thingforge│                            │
│ │ ◔ Twisted Vase 62 % · 1 h ⏸│ │ ← print bar      │ Printers   │                            │
│ └──────────────────────────┘ │                   │  Workshop  │                            │
│ (Discover … Printer)   ( ⌕ ) │                   │ ⚙︎ Settings │                            │
└──────────────────────────────┘                   └────────────┴────────────────────────────┘
```
On iPhone, Search is the circle (⌕) at the bar's trailing end. As a page scrolls down, the bar shrinks to the selected tab and the print bar moves inline beside it.

- **SwiftUI `TabView` with the sidebar-adaptable style** (`RootView`): Discover · Create · Library · Printer, then Search. Library's value is still `RootView.Section.projects`. Lay out by Apple's size class for structure and our layout classes for density, never by device ([`conventions/ui.md`](../conventions/ui.md) rule 3). The bar uses ForgeUI's three tab-bar wrappers (`Kit/Adaptations.swift`), as the Gallery does ([`conventions/ui.md`](../conventions/ui.md) rules 4, 6 and 11):
  - **Search in its own circle:** `Tab(value: .search, role: .search)` with `searchTabInOwnCircle()`, which sets it apart at the trailing end of the bar that floats at the bottom (`tabViewSearchActivation(.searchTabSelection)` at compact width); in a regular-width window the sidebar-adaptable bar places the search tab itself (`.automatic`), so search shows once. Its page keeps its field under the title and Browse before anything is typed.
  - **The bar shrinks as a page scrolls:** `minimizesTabBarOnScroll()` (`tabBarMinimizeBehavior(.onScrollDown)`).
  - **The print bar is the status accessory:** `statusAccessory(isEnabled:)` (`tabViewBottomAccessory`), below.
- **iPad:** the top tab bar on every tab but Library; on Library the sidebar (`defaultAdaptableTabBarPlacement`), with Library's sections (Models, Prints, Captures), its folders ("saving here" on the save location) and each saved printer with how far its print is. The extra rows are `TabSection`s kept out of the top bar with `defaultVisibility(.hidden, for: .tabBar)`, which needs `tabViewCustomization`; nothing is customisable. They exist only in regular width and height: a bottom tab bar (iPhone, landscape included) ignores `defaultVisibility` and would show them as tabs. A Library row sets `AppRouter.libraryFilter`; a printer row selects that printer.
- **Settings** is not a tab: a toolbar button (gear) on each tab's root screen, and the bottom of the iPad sidebar (`tabViewSidebarBottomBar`).
- **The current-print bar** (`PrintAccessory`, through ForgeUI's `statusAccessory(isEnabled:)`): the file, a progress ring, progress and time left, Pause or Resume (when the connector can control jobs). A tap opens Printer. It sits above the tab bar and moves inline beside it once the bar shrinks, showing the file and Pause only; while hidden it keeps its place, so pages don't jump. Shown only while the selected printer has a job, never on Printer (it would repeat the page), and not while a screen applies `.hidesPrintBar()` (Create's camera page). The bar has a fixed height, so its text stops growing at xxxLarge and a long press shows it full size (the large content viewer); checked at the largest size on the iPhone 17e.
- **The router** (`AppRouter`): `tab`, `project`, `searchQuery` (opens Search with the query) and `libraryFilter` (`.all`, `.models`, `.prints`, `.captures`, `.folder(id)`; opens Library on it).
- **With the rebuilt screens** (`overhaul.rebuilt`; their record: [`ui/screens.md`](../ui/screens.md), *The shell* and *Demo mode*): each window keeps its tab between launches (`@SceneStorage("shell.tab")`), the accessory is `ShellAccessoryView` (the print, and demo mode's Demo capsule and Exit), and the router also takes the links in *Links*, below.

| Tab | For | First version (Phase) |
|---|---|---|
| **Discover** | Finding something to print: Featured, Thingforge Originals, Saved; import from a link; later search across catalogue sites | The home: stories, Featured, Simple shapes (Originals), Recent projects, Saved, categories, model pages with fit (built, [`discover.md`](../features/discover.md)) · time estimates (after 2b) · sites through their APIs (forge D-59) |
| **Create** | Making something, camera first (D-45, [`create.md`](../features/create.md)): a live camera with a describe field, dimension prompts, LiDAR measuring, photos, Object Capture and import; every dimension shows its source and confidence | Camera, measuring, photos, capture saved to a project (built) · Import (1) · Reconstruction (4) · Describe → design (5) |
| **Library** (was Projects) | Everything in your folders: projects, prints and captures as cards; where new projects save (title menu); opens the plate | Grid and list with Quick Look thumbnails, scopes, search, empty state, project page with Slice and Print Again (built, [`app/overview.md`](overview.md#library-tab)) · several folders (A1) · *Continue* (A3) |
| **Printer** | Live status, webcam, controls, tunes, macros, files, calibration, connection; sections follow the connector's capabilities, down to "export only" (D-39) | Phase 1 (Moonraker) · Export and OctoPrint (public beta) |
| **Search** | One search over Discover, your projects and help, grouped by source | Catalogue sources, projects and help (built) · connected sites as they join |

**Settings** (from the gear): printers (connector, address, machine profile, hardware) and hub pairing, profiles, storage location, slicer default, AI provider and budget, notifications, units, Help (tips, help pages, the welcome, and Problem reports: [`problem-reports.md`](problem-reports.md)), licenses, and demo mode (sample projects and a simulated printer, for trying the app and for App Review: [`store/app-review.md`](../store/app-review.md)).

## Links
`AppLink` (`App/Sources/Shell/AppLink.swift`) reads a `forge://` link, from a Live Activity, a notification, Spotlight, Shortcuts or another app; `AppRouter.open(_:)` opens it. An unknown or malformed link (a bad id, no path, `..`, no key) opens nothing.

| Link | Opens |
|---|---|
| `forge://printer` | The Printer tab |
| `forge://printer/<printer id>` | That saved printer |
| `forge://projects` | Library |
| `forge://create/camera` | Create's camera, for a part |
| `forge://library/project/<location id>/<path>` | A project's page, in one of Library's locations |
| `forge://library/folder/<location id>[/<path>]` | A location, or a folder in it |
| `forge://library/file/<location id>/<path>` | A model or G-code file's page |
| `forge://model/<source>/<key>` | A catalog model's page, on Discover |
| `forge://settings[/<page>]` | Settings, or one of its pages: `printers`, `notifications`, `ai`, `ai-advanced`, `discover-sources`, `hidden`, `help`, `problem-reports`, `performance`, `licenses` |

With the switch off, only the first three hosts open (`printer`, `projects`, `create/camera`), as before the rebuild. `-overhaul.rebuilt YES` lasts only for the process it starts: a link that launches the app, a copy iOS already has running (which `xcrun simctl launch` without `--terminate-running-process` brings forward), or a test's launch over such a copy runs without it, with today's screens from the start. To keep the rebuilt screens across launches, turn the switch on in Settings › Developer, which writes it into the app's defaults.

## Discover (D-33)
- **The home** (built, [`discover.md`](../features/discover.md)): a row of story cards, then rows with See All (Featured's lists, Simple shapes, Recent projects, Saved, later each connected site), Browse by category across sources, a note on sharing pages from other sites. App Store–like but calmer; system controls only.
- **Model card:** pictures, name, author, license, source; "fits your bed" for the current printer; time and filament from an on-device estimate with the current profile; Save · Open in Workspace · Print.
- **Import from a link or the share sheet** (share extension, built: [`files-and-ar.md`](files-and-ar.md)): files and links to files go into a new or chosen project with their source in `forge.json` (`sources`); a shared page is kept as a link. Author and license come with the catalogue APIs.
- **Licenses everywhere:** on every card and export; No-Derivatives models can't be opened in Design; attribution travels with shares.
- **Sources** (D-33, decided): links and the share sheet → Originals → Featured (`forge` `catalog/featured.json`) → official site APIs only, MyMiniFactory first, then Thingiverse after a hands-on test (`forge` `docs/research/catalogue-apis.md`). No scraping; no site API keys in the app.

## The Workspace
Every project opens in the same Workspace: navigator, canvas, inspector; modes Prepare · Preview · Compare · Design · Print. Its layouts per layout class are in `forge` `docs/ui-design.md`.

## On other platforms
Android uses the same five destinations in Material's navigation suite (bottom bar, rail, or drawer by the same layout classes), its own components, and the same words, tokens, and flows (`forge` `docs/platforms.md`).
