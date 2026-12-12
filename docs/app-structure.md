# App structure: navigation and top-level screens

_Status: built as described below; the navigation rework is decided and planned (2026-12-12). Screens and flows: [`ios-app.md`](ios-app.md). Shared plan in the `forge` repo: `docs/ui-design.md` (layout classes, the Workspace), `docs/platforms.md` (what Android and the web share). This page is the app's own summary; when they disagree, update both in the same change._

## Where it's going (navigation rework, decided 2026-12-12)
Decided with Alex after two rounds of mockups (forge D-33 update and D-12 rev 6, forge [#98](https://github.com/h3ckman/forge/pull/98); plan [`plans/navigation-rework.md`](plans/navigation-rework.md); mockups [`mockups/navigation-rework/`](mockups/navigation-rework/README.md)). This page describes today's app below; the build follows the plan's steps.
- **Tabs:** Discover · Create · **Library** · Printer · **Search**, five equal tabs in one bar. Search is an ordinary `Tab`, not `Tab(role: .search)` (which iOS draws as a separate circle), with its field at the top and **Browse** before typing: categories, sources, your library, the printer, help.
- **Library** replaces Projects: a grid with *All · Models · Prints · Captures*, *Continue*, project pages led by **Slice**, and where new projects save in its title menu. Nothing about storage is asked at first launch.
- **The plate** (today's Workspace) is opened from *New Plate*, *Slice*, and Discover's *Open on the Plate*; closing one with changes asks *Keep this plate?*.
- **Create** has two goals (Part · Scan) and a typing page ([`create.md`](create.md)).
- **The current-print bar** shows only while something prints, never on Create's camera page.

## Principle: use what you want (D-36)
Every tab works without the others being set up. Discover, Create, and Projects need no printer; slicing with no printer connected uses a printer profile and ends in Save or Share instead of Print; the Printer tab needs no projects folder. First run asks "What would you like to do?" (Find a model · Scan something · Slice a file · Connect a printer · Set up everything) and goes straight there. A tab whose setup is missing shows what it does and one button to set it up, never an error.

## Top level

```
iPhone (compact)                                   iPad (medium and wider)
┌──────────────────────────────┐                   ┌────────────┬────────────────────────────┐
│ Discover                 ⚙︎   │                   │ ⌕ Search   │                            │
│                              │                   │ Discover   │                            │
│  Featured · Originals · Saved│                   │ Create     │   selected tab's content   │
│                              │                   │ Projects   │                            │
│                              │                   │   v arches │                            │
│                              │                   │   bracket  │                            │
│ ┌──────────────────────────┐ │                   │ Printer    │                            │
│ │ ▶ tower.gcode 42% · 31 m │ │ ← print accessory │   Ender 3  │                            │
│ └──────────────────────────┘ │                   │            │                            │
│ Discover Create Projects Printer   ⌕ │           │ ⚙︎ Settings │                            │
└──────────────────────────────┘                   └────────────┴────────────────────────────┘
```

- **SwiftUI `TabView` with the sidebar-adaptable style:** a tab bar when the window is compact, a sidebar otherwise. Lay out by window size class, never by device (`forge` `docs/ui-design.md`).
- **Tabs:** Discover · Create · Projects · Printer, then **Search** as `Tab(role: .search)`, which the system sets apart at the end of the tab bar.
- **Settings** is not a tab: a toolbar button (gear) on each tab's root screen, and an item at the bottom of the iPad sidebar.
- **Current-print accessory** above the tab bar (`tabViewBottomAccessory`; check the iOS 27 SDK): file, progress, time left, temperatures. Tap → Printer.
- **Sidebar extras on iPad:** recent projects under Projects and printers under Printer, so the common jumps are one tap.

| Tab | For | First version (Phase) |
|---|---|---|
| **Discover** | Finding something to print: Featured, Thingforge Originals, Saved; import from a link; later search across catalogue sites | The home: stories, Featured, Simple shapes (Originals), Recent projects, Saved, categories, model pages with fit (built, [`discover.md`](discover.md)) · time estimates (after 2b) · sites through their APIs (forge D-59) |
| **Create** | Making something, camera first (D-45, [`create.md`](create.md)): a live camera with a describe field, dimension prompts, LiDAR measuring, photos, Object Capture and import; every dimension shows its source and confidence | Camera, measuring, photos, capture saved to a project (built) · Import (1) · Reconstruction (4) · Describe → design (5) |
| **Library** (was Projects) | Everything in your folders: projects, prints and captures as cards; where new projects save (title menu); opens the plate | Grid and list with Quick Look thumbnails, scopes, search, empty state, project page with Slice and Print Again (built, [`ios-app.md`](ios-app.md#library-tab)) · several folders (A1) · *Continue* (A3) |
| **Printer** | Live status, webcam, controls, tunes, macros, files, calibration, connection; sections follow the connector's capabilities, down to "export only" (D-39) | Phase 1 (Moonraker) · Export and OctoPrint (public beta) |
| **Search** | One search over Discover, your projects and help, grouped by source | Catalogue sources, projects and help (built) · connected sites as they join |

**Settings** (from the gear): printers (connector, address, machine profile, hardware) and hub pairing, profiles, storage location, slicer default, AI provider and budget, notifications, units, Help (tips, help pages, the welcome, and Problem reports: [`problem-reports.md`](problem-reports.md)), licenses, and demo mode (sample projects and a simulated printer, for trying the app and for App Review: [`store/app-review.md`](store/app-review.md)).

## Discover (D-33)
- **The home** (built, [`discover.md`](discover.md)): a row of story cards, then rows with See All (Featured's lists, Simple shapes, Recent projects, Saved, later each connected site), Browse by category across sources, a note on sharing pages from other sites. App Store–like but calmer; system controls only.
- **Model card:** pictures, name, author, license, source; "fits your bed" for the current printer; time and filament from an on-device estimate with the current profile; Save · Open in Workspace · Print.
- **Import from a link or the share sheet** (share extension, built: [`files-and-ar.md`](files-and-ar.md)): files and links to files go into a new or chosen project with their source in `forge.json` (`sources`); a shared page is kept as a link. Author and license come with the catalogue APIs.
- **Licenses everywhere:** on every card and export; No-Derivatives models can't be opened in Design; attribution travels with shares.
- **Sources** (D-33, decided): links and the share sheet → Originals → Featured (`forge` `catalog/featured.json`) → official site APIs only, MyMiniFactory first, then Thingiverse after a hands-on test (`forge` `docs/research/catalogue-apis.md`). No scraping; no site API keys in the app.

## The Workspace
Every project opens in the same Workspace: navigator, canvas, inspector; modes Prepare · Preview · Compare · Design · Print. Its layouts per size class are in `forge` `docs/ui-design.md`.

## On other platforms
Android uses the same five destinations in Material's navigation suite (bottom bar, rail, or drawer by the same size classes), its own components, and the same words, tokens, and flows (`forge` `docs/platforms.md`).
