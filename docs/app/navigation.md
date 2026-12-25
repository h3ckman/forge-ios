# Navigation

_Status: current ([forge-ios#415](https://github.com/h3ckman/forge-ios/issues/415), [forge-ios#428](https://github.com/h3ckman/forge-ios/issues/428)). Updated: 2026-12-23. Built from the navigation rework ([`plans/done/navigation-rework.md`](../plans/done/navigation-rework.md); [#137](https://github.com/h3ckman/forge-ios/issues/137)), the Gallery's tab bar ([#244](https://github.com/h3ckman/forge-ios/issues/244), PR [#248](https://github.com/h3ckman/forge-ios/pull/248)) and the rebuilt shell with the `forge://` links ([#375](https://github.com/h3ckman/forge-ios/issues/375)). Screens and flows: [`app/overview.md`](overview.md); the screens' record: [`ui/screens.md`](../ui/screens.md). Shared plan in the `forge` repo: `docs/ui-design.md` (layout classes), `docs/platforms.md` (what Android and the web share). This page is the app's own summary; when they disagree, update both in the same change._

## Principle: use what you want (D-36)
Every tab works without the others being set up. Discover, Create and Library need no printer; slicing with no printer ends in Export instead of Print; the Printer tab needs no projects folder. The first run is one welcome, then Discover; its *Try the Demo Printer* turns on demo mode. A tab whose setup is missing shows what it does and one button to set it up, never an error.

## Top level

```
iPhone (compact)                                   iPad (medium and wider), on Library
┌──────────────────────────────┐                   ┌────────────┬────────────────────────────┐
│ Discover                 ⚙︎   │                   │ Discover   │                            │
│                              │                   │ Create     │                            │
│  Featured · Originals · Saved│                   │  Plates    │   selected tab's content   │
│                              │                   │ Library    │                            │
│                              │                   │  Models …  │                            │
│                              │                   │ Printer    │                            │
│                              │                   │ Search     │                            │
│                              │                   │ Locations  │                            │
│ ┌──────────────────────────┐ │                   │  Thingforge│                            │
│ │ ◔ Twisted Vase 62 % · 1 h ⏸│ │ ← print bar      │ Printers   │                            │
│ └──────────────────────────┘ │                   │  Workshop  │                            │
│ (Discover … Printer)   ( ⌕ ) │                   │ ⚙︎ Settings │                            │
└──────────────────────────────┘                   └────────────┴────────────────────────────┘
```
On iPhone, Search is the circle (⌕) at the bar's trailing end. As a page scrolls down, the bar shrinks to the selected tab and the print bar moves inline beside it.

- **SwiftUI `TabView` with the sidebar-adaptable style** (`RootView`): Discover · Create · Library · Printer, then Search. Library's value in the code is still `RootView.Section.projects`. Lay out by Apple's size class for structure and our layout classes for density, never by device ([`conventions/ui.md`](../conventions/ui.md) rule 3). The bar uses ForgeUI's three tab-bar wrappers (`Kit/Adaptations.swift`), as the Gallery does ([`conventions/ui.md`](../conventions/ui.md) rules 4, 6 and 11):
  - **Search in its own circle:** `Tab(value: .search, role: .search)` with `searchTabInOwnCircle()`, which sets it apart at the trailing end of the bar that floats at the bottom (`tabViewSearchActivation(.searchTabSelection)` at compact width); in a regular-width window the sidebar-adaptable bar places the search tab itself (`.automatic`), so search shows once. Its field reads "Models, Library, Printer and Help"; before anything is typed it shows Suggested, Recent Searches, Browse by Category, Sources, Your Library, Printer and Help. Results group as Top Result, Your Library, Printer Files and Help, with scopes All, Thingforge and each signed-in site.
  - **The bar shrinks as a page scrolls:** `minimizesTabBarOnScroll()` (`tabBarMinimizeBehavior(.onScrollDown)`).
  - **The accessory:** `statusAccessory(isEnabled:)` (`tabViewBottomAccessory`), below.
- **Each window keeps its tab** between launches (`@SceneStorage("shell.tab")`).
- **iPad:** the top tab bar on every tab but Library; on Library the sidebar (`defaultAdaptableTabBarPlacement`; on an iPad larger than the mini, in portrait, iOS opens it over the page). In a regular-width window narrower than 800 points, such as an iPad mini in portrait, Library keeps the top bar too, and Discover's tab reads *Browse*, so that Printer fits in the bar; the page is still titled Discover ([#164](https://github.com/h3ckman/forge-ios/issues/164), [before and after](../reports/2026-12-24-ipad-mini-tabs.md)). `TabBarUITests` checks it, by hand on an iPad simulator. The sidebar has Create › Plates (the plates in progress), Library's kinds (Models, G-code, Scans), *Locations* (every folder, "Saving here" on the save location) and *Printers* (each saved printer with how far its print is). The extra rows are `TabSection`s kept out of the top bar with `defaultVisibility(.hidden, for: .tabBar)`, which needs `tabViewCustomization`; nothing is customizable. They exist only in regular width and height: a bottom tab bar (iPhone, landscape included) ignores `defaultVisibility` and would show them as tabs. A Library row sets `AppRouter.libraryFilter`; a printer row selects that printer.
- **Settings** is not a tab: a gear on each tab's root screen, and the bottom of the iPad sidebar (`tabViewSidebarBottomBar`). It opens as a sheet.
- **The accessory** (`ShellAccessoryView`, through ForgeUI's `statusAccessory(isEnabled:)`): the current print (the file, a progress ring, progress and time left, Pause or Resume when the connector can control jobs; a tap opens Printer), and in demo mode a *Demo* capsule before it and *Exit* after it (Exit asks first). It sits above the tab bar and moves inline beside it once the bar shrinks. The print shows only while the selected printer has a job, never on Printer (it would repeat the page), and not while a screen applies `.hidesPrintBar()` (Create's camera). The bar has a fixed height, so its text stops growing at xxxLarge and a long press shows it full size (the large content viewer).
- **The router** (`AppRouter`): `tab`, `project`, `searchQuery` (opens Search with the query), `libraryFilter` (`.all`, `.models`, `.prints` for G-code, `.captures` for Scans, `.folder(id)`; opens Library on it), and the links in *Links*, below.

| Tab | For | What's built |
|---|---|---|
| **Discover** | Finding something to print: Featured, Thingforge Originals, Saved, and the sites you sign in to | The home and model pages ([`discover.md`](../features/discover.md)); MyMiniFactory and Thingiverse once signed in (forge D-59) |
| **Create** | Making something ([`create.md`](../features/create.md)): the camera, the generators, Describe It, Make a Part, New Plate and Import | Home, camera with LiDAR measuring and Object Capture, the typing page, Sampo3D's generators, the plate |
| **Library** | Everything in your folders: projects, models, G-code and scans; plates in progress under Continue; where new projects save (title menu) | The file browser, kinds, search, project pages with Print… ([`app/overview.md`](overview.md#library-tab)) |
| **Printer** | Status, temperatures, camera, Send G-code, Printer Health, Emergency Stop; parts follow the connector's capabilities, down to export only (D-39) | Moonraker and OctoPrint, and export |
| **Search** | One search over Discover, your Library, the printer's files and Help | All of these, and connected sites as they join |

**Settings** (from the gear), in order: Printers and Notifications; Units; Appearance (Match Device, Light, Dark); Printing Defaults (Default Material); Create (Open Create on the Camera); AI (Automatic, Apple on device, Thingforge's on-device model, No AI; Advanced › Use Claude with Your API Key); Discover (Sources, Hidden); Help (tips, help pages, the welcome, and Problem Reports: [`problem-reports.md`](problem-reports.md)); Demo Mode (sample projects and the simulated printer "Workshop", for trying the app and for App Review: [`store/app-review.md`](../store/app-review.md)); Developer; About (Version, Source Code, Licenses).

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

The `forge://` scheme keeps the name Forge from before the rename; people never see it.

## Discover (D-33)
- **The home** (built, [`discover.md`](../features/discover.md)): Featured, Thingforge Originals, Continue, Saved, Browse by Category, and a card for models from other sites. Thingforge's own content needs no account; MyMiniFactory and Thingiverse join once signed in on the site's own page. Links out to MyMiniFactory, Thingiverse, Printables, Cults3D and MakerWorld open in Safari.
- **Model cards:** the picture, name, maker, the license, whether it fits the bed, and a mark when a source says AI made it; a card's menu saves, shares or hides it.
- **The model page** (`App/Sources/ModelPage`): *Print…*, *Download* (then "In Library"), *Get on <Site>* for link-only models, *View in 3D* over the pictures, Share, *Save* / *Saved*, *Report on <Site>…*, *Hide This Model*, *Hide Models by <name>*; *Sizes* for Thingforge Originals. View in AR is on the plate only.
- **The share sheet** (share extension, built: [`files-and-ar.md`](files-and-ar.md)): files and links to files go into a new or chosen project with their source in `forge.json` (`sources`); a shared page is kept as a link.
- **Licenses everywhere:** on every card and model page; attribution travels with shares.
- **Sources** (D-33, decided): links and the share sheet, Originals, official site APIs only. No scraping; no site API keys in the app.

Not built yet: a daily Featured list fetched from `featured.json`, time and weight estimates on model pages, photos marked as photos, an offline Discover, and Customize.

## On other platforms
Android uses the same five destinations in Material's navigation suite (bottom bar, rail, or drawer by the same layout classes), its own components, and the same words, tokens, and flows (`forge` `docs/platforms.md`).
