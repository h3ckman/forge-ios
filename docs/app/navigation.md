# App structure: navigation and top-level screens

_Status: built as described below; the navigation rework is decided and being built (2026-12-12): the tab bar, the current-print bar and the iPad sidebar are in ([#137](https://github.com/h3ckman/forge-ios/issues/137)), and since 2026-12-15 the tab bar is the Gallery's (Search in its own circle, the bar shrinking, the print bar inline; forge-ios [#244](https://github.com/h3ckman/forge-ios/issues/244), PR [#248](https://github.com/h3ckman/forge-ios/pull/248)). Screens and flows: [`app/overview.md`](overview.md). Shared plan in the `forge` repo: `docs/ui-design.md` (layout classes, the Workspace), `docs/platforms.md` (what Android and the web share). This page is the app's own summary; when they disagree, update both in the same change._

## Where it's going (navigation rework, decided 2026-12-12)
Decided with Alex after two rounds of mockups (forge D-33 update and D-12 rev 6, forge [#98](https://github.com/h3ckman/forge/pull/98); plan [`plans/navigation-rework.md`](../plans/navigation-rework.md); mockups [`mockups/navigation-rework/`](../mockups/navigation-rework/README.md)). This page describes today's app below; the build follows the plan's steps.
- **Tabs:** Discover · Create · **Library** · Printer in the bar, and **Search** in its own circle at the trailing end (the Gallery's tab bar, Alex's pick at checkpoint 0a; forge D-33), with its field at the top and **Browse** before typing: categories, sources, your library, the printer, help.
- **Library** replaces Projects: a grid with *All · Models · Prints · Captures*, *Continue*, project pages led by **Slice**, and where new projects save in its title menu. Nothing about storage is asked at first launch.
- **The plate** (today's Workspace) is opened from *New Plate*, *Slice*, and Discover's *Open on the Plate*; closing one with changes asks *Keep this plate?*.
- **Create** has two goals (Part · Scan) and a typing page ([`create.md`](../features/create.md)).
- **The current-print bar** shows only while something prints, never on Printer or Create's camera page (built, below).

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
  - **Search in its own circle:** `Tab(value: .search, role: .search)` with `searchTabInOwnCircle()` (`tabViewSearchActivation(.searchTabSelection)`), which sets it apart at the bar's trailing end. Its page keeps its field under the title and Browse before anything is typed.
  - **The bar shrinks as a page scrolls:** `minimizesTabBarOnScroll()` (`tabBarMinimizeBehavior(.onScrollDown)`).
  - **The print bar is the status accessory:** `statusAccessory(isEnabled:)` (`tabViewBottomAccessory`), below.
- **iPad:** the top tab bar on every tab but Library; on Library the sidebar (`defaultAdaptableTabBarPlacement`), with Library's sections (Models, Prints, Captures), its folders ("saving here" on the save location) and each saved printer with how far its print is. The extra rows are `TabSection`s kept out of the top bar with `defaultVisibility(.hidden, for: .tabBar)`, which needs `tabViewCustomization`; nothing is customisable. They exist only in regular width and height: a bottom tab bar (iPhone, landscape included) ignores `defaultVisibility` and would show them as tabs. A Library row sets `AppRouter.libraryFilter`; a printer row selects that printer.
- **Settings** is not a tab: a toolbar button (gear) on each tab's root screen, and the bottom of the iPad sidebar (`tabViewSidebarBottomBar`).
- **The current-print bar** (`PrintAccessory`, through ForgeUI's `statusAccessory(isEnabled:)`): the file, a progress ring, progress and time left, Pause or Resume (when the connector can control jobs). A tap opens Printer. It sits above the tab bar and moves inline beside it once the bar shrinks, showing the file and Pause only; while hidden it keeps its place, so pages don't jump. Shown only while the selected printer has a job, never on Printer (it would repeat the page), and not while a screen applies `.hidesPrintBar()` (Create's camera page). The bar has a fixed height, so its text stops growing at xxxLarge and a long press shows it full size (the large content viewer); checked at the largest size on the iPhone 17e.
- **The router** (`AppRouter`): `tab`, `project`, `searchQuery` (opens Search with the query) and `libraryFilter` (`.all`, `.models`, `.prints`, `.captures`, `.folder(id)`; opens Library on it).

| Tab | For | First version (Phase) |
|---|---|---|
| **Discover** | Finding something to print: Featured, Thingforge Originals, Saved; import from a link; later search across catalogue sites | The home: stories, Featured, Simple shapes (Originals), Recent projects, Saved, categories, model pages with fit (built, [`discover.md`](../features/discover.md)) · time estimates (after 2b) · sites through their APIs (forge D-59) |
| **Create** | Making something, camera first (D-45, [`create.md`](../features/create.md)): a live camera with a describe field, dimension prompts, LiDAR measuring, photos, Object Capture and import; every dimension shows its source and confidence | Camera, measuring, photos, capture saved to a project (built) · Import (1) · Reconstruction (4) · Describe → design (5) |
| **Library** (was Projects) | Everything in your folders: projects, prints and captures as cards; where new projects save (title menu); opens the plate | Grid and list with Quick Look thumbnails, scopes, search, empty state, project page with Slice and Print Again (built, [`app/overview.md`](overview.md#library-tab)) · several folders (A1) · *Continue* (A3) |
| **Printer** | Live status, webcam, controls, tunes, macros, files, calibration, connection; sections follow the connector's capabilities, down to "export only" (D-39) | Phase 1 (Moonraker) · Export and OctoPrint (public beta) |
| **Search** | One search over Discover, your projects and help, grouped by source | Catalogue sources, projects and help (built) · connected sites as they join |

**Settings** (from the gear): printers (connector, address, machine profile, hardware) and hub pairing, profiles, storage location, slicer default, AI provider and budget, notifications, units, Help (tips, help pages, the welcome, and Problem reports: [`problem-reports.md`](problem-reports.md)), licenses, and demo mode (sample projects and a simulated printer, for trying the app and for App Review: [`store/app-review.md`](../store/app-review.md)).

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
