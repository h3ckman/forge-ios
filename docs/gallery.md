# The Gallery

**Status:** Current (Phase 0a, [forge-ios#233](https://github.com/h3ckman/forge-ios/issues/233)) · **Updated:** 2026-12-15 · **Part of:** forge D-63, forge `docs/plans/polish/00-phase-0.md` and its spec `phase-0/gallery.md`

The Gallery is a small app in this repo that shows everything Thingforge's screens are built from:
- iOS's own controls, as Apple ships them (the **native** entries);
- our kit: components and patterns in `Packages/ForgeUI` (the **kit** entries);
- from Phase 0b, **scenes** that combine them with live sample data;
- the **foundations**: colour, type, spacing and shapes, symbols, motion, haptics, glass.

It's where a session looks before it builds a screen, where Alex reviews the look, and where the tests get their cases. It shows the code that ships, so there's one source of truth. The rules every entry follows are [`ui-rules.md`](ui-rules.md), bundled into the app and shown on its Rules tab.

## Kit first
A screen is built only from kit pieces (rule 2). When it needs something the kit lacks:
1. **Look** for it in the Gallery.
2. **Add it to the kit first:** in `Packages/ForgeUI/Sources/ForgeUI/Kit/`, taking plain values (never app models), then a Gallery entry with sample data, its variants, every state, the rules it follows and its snapshots.
3. **Build** the screen from kit pieces, with no one-off styling.
4. **Review:** the PR shows the Gallery's snapshot differences and the screen's images.

## Running it
- **Simulator:** open `Forge.xcodeproj`, pick the **Gallery** scheme and any iPhone or iPad simulator, and Run. Or from a terminal:
  ```bash
  xcodebuild -project Forge.xcodeproj -scheme Gallery -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' build
  ```
  It depends only on ForgeUI and ForgeTokens, so it builds without SlicerKit's engine.
- **iPhone or iPad:** the Gallery signs with the same gitignored `Config/Signing.local.xcconfig` as the app (copy the `.example` and set your Team ID). Its bundle id is `$(FORGE_BUNDLE_PREFIX).gallery`, so a free personal team spends one more App ID on it. Pick your device in Xcode's run destination and Run.
- It needs no printer, account, network or app data: its sample data is inside it, made up and ours.

## What's in it
- **The shell:** Browse · Scenes · Foundations · Rules, and Search in its own circle (`Tab(role: .search)` on a searchable `TabView` with ForgeUI's `searchTabInOwnCircle()`; in iOS 27 the search tab otherwise sits in the capsule). On iPad the tabs become a sidebar (`.sidebarAdaptable`) that lists Browse's groups. On iPhone the bar minimizes as you scroll.
- **The environment bar** sits in the tab bar's bottom accessory: it shows the current switches ("Dark · Thingforge · AX2") and opens the **Environment** sheet: Appearance, Theme (System or Thingforge), Complexion (Phase 0b), Text size (all twelve), Contrast, Direction, sample Language (English, Long, Pseudo, Arabic), stage Width on iPad, and Motion: a speed slider for our own animations from Slow (five times slower) to twice, with presets, and Reduced (native motion follows the device). Everything applies live to every page and sheet; Reset to Device puts it back. Reduce Transparency and Bold Text come only from the device's Settings.
- **Browse:** a large "Gallery" with a count, the horizontal menu (All · Native · Components · Patterns · Scenes · Drafts) stuck under the bar, the nested View menu (sort, show as, filter, pinned only, What's New), Pinned, then one section per group with See All. Long-press a card for a larger live preview, Pin, Copy Code and Show Rules.
- **Search:** scopes (All · Native · Kit · Scenes · Rules), tokens (`group:`, `status:`, `layer:`, `rule:`; type `rule:7` and a space), recent searches and suggestions, results grouped by layer with the matching words highlighted.
- **The entry page:** the live stage over a backdrop (Plain, Grouped, Photo, Dark Photo, Busy Texture), variants in the horizontal menu, states as tabs, the entry's controls in an inspector (a sheet on iPhone), and Pin, Compare (System beside Thingforge, or Light beside Dark), Replay and Share in the toolbar. The Controls panel's Size section sets an inline entry's control size (mini to extra large), a width and height whose ranges go past sensible on purpose, padding and scroll margins, with Stress to break it and Reset. Whole-screen entries (tab bars, split views, navigation, presentations) show on cards and the stage as a picture drawn in a window of their own, and run live in Full Screen: live inside the Gallery's own navigation, their bars and titles would join the Gallery's and break its navigation. Every card is such a picture; while it's drawn, its frame prints itself in (the kit's `PrintingPlaceholder`), and pictures are kept on disk, so the next launch shows them at once ("Performance" below). About lists when to use it and when not, its rules as chips, where it's used, what it's built from, how it moves, its code with Copy, its checks and its history.
- **What's New** lists the entries added since you last opened the Gallery; the first tip points at the environment bar.

## The registry
`Gallery/Sources/Registry/` holds the one list. Each entry is declared once, as a `GalleryEntry` in its group's file under `Gallery/Sources/Entries/` (native entries in `Native/<Group>.swift`, kit entries in `Kit/`), and `Registry.all` gathers the groups. An entry declares:
- `id` (`native.toggles`, `kit.horizontal-menu`; stable forever), `name`, one-line `summary`, `group`, `layer`, `status`, `platforms`;
- its `variants` and `states` (the first of each is the default, shown on its card);
- its `controls` (`EntryControl`: toggles, choices, counts, and the shared Text length and Items);
- the `rules` it follows (numbers in `ui-rules.md`), what it's `builtFrom`, the app screens it's `usedIn`;
- `whenToUse`, `whenNotToUse`, `motion` (how it appears and leaves, and its Reduce Motion version), and a code `snippet`;
- its `stage` (`.inline(minHeight:)` for a control, `.screen` for a whole screen or anything that presents) and default `backdrop`;
- the `view`, built from an `EntryContext`: the variant, the state, the controls' values, and the sample language. Sample words go through `context.text("…")` so the Language switch reaches them; identifiers come from `context.id("part")`.

Browse, Search, the entry pages, the snapshot matrix and the accessibility identifiers (`GalleryID`) are generated from this list; Phase 0c adds the accessibility audits and UI tests the same way.

## Adding an entry
1. Native: add a `static let` `GalleryEntry` to its group's file in `Gallery/Sources/Entries/Native/` and put it in the group's `all`. Kit: add the piece to `Packages/ForgeUI/Sources/ForgeUI/Kit/` first, then its entry in `Gallery/Sources/Entries/Kit/`.
2. Draw it as a `private struct` view taking the `EntryContext`. A native entry is never restyled beyond what the theme sets (rule 1): never set its tint, fonts or colours.
3. Something that presents (a sheet, alert, popover) uses `stage: .screen`, keeps a button on the stage that presents it, and also presents on appearing when `\.presentsOnAppear` is true (the stage and snapshots, not cards).
4. Cite at least one rule. Run the Gallery's tests: `RegistryTests` checks ids, rules, variants and states; the snapshot suite records the new entry's pictures on its first run. Look at each and commit them.

## The matrix
`GallerySnapshotTests` draws every native and kit entry from the registry, with the shared helper in `TestSupport/Snapshot.swift` ([`snapshot-tests.md`](snapshot-tests.md)):

| Environment | Name | Draws |
|---|---|---|
| iPhone, Light, System theme | `iphone-light-system` | The default variant and state, then every other variant and every other state |
| iPhone, Dark, Thingforge | `iphone-dark` | The default variant and state |
| iPad, Light, Thingforge | `ipad-light` | The default variant and state |
| iPhone, `accessibility3` text | `iphone-ax3` | The default variant and state |
| iPhone, Dark, Increased Contrast | `iphone-dark-contrast` | The default variant and state |

iPad-only entries take the iPad environment for their variants and states. A whole-screen entry draws at the device's window size; any other entry at its stage's size, as tall as it wants to be. The matrix draws at 1× (the app's references are 2×), to keep its hundreds of pictures small. Entries that would focus a field on appearing don't under the tests (`\.isGallerySnapshot`), since a keyboard can't be drawn into a snapshot. References are `Gallery/Tests/Snapshots/<entry>--<variant>--<state>--<environment>.png`, recorded on the iPhone 18 Pro Max simulator like the app's. The full text-size and complexion sweeps are drawn on demand and not committed (Phase 0c).

Run the Gallery's tests alone with the Gallery scheme (its plan is `Gallery.xctestplan`):
```bash
xcodebuild test -project Forge.xcodeproj -scheme Gallery -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' ARCHS=arm64
```
The `Forge` plan includes `GalleryTests` too, and the `Unit` plan skips `GallerySnapshotTests` like the app's snapshot suites.

## Performance
Every card on Browse, Search and See All is a picture of its entry drawn in an offscreen window (`Gallery/Sources/EntryPage/ScreenPicture.swift`, `ScreenRenderer`), since live entries carry navigation stacks of their own. Drawing one costs the main thread, so the renderer works to keep that cost off the screen the person is looking at:
- **Nothing before the first frame.** A visible window, even one behind the app, is laid out in the same commit as the app's own window; the first card's window used to hold Browse's first frame back by about 220 ms. The renderer now waits for the app's first frame (two display-link ticks) before opening any.
- **Visible first, and only while needed.** Three windows at once, so their 200 ms waits for layout overlap; the newest request goes first, since the cards the lazy grid made last are the ones on screen; a card that leaves the screen before its turn is dropped, and one cut short mid-draw isn't kept.
- **Kept.** In memory under a 96 MB budget (`NSCache`, which also lets go under memory pressure), and on disk as HEIC in `Caches/GalleryPictures/<build>/`, keyed by entry, variant, state, control values, sample language, appearance, contrast, bold text, text size, Reduce Motion, direction, the theme's tint, size and scale. `<build>` is the linker's UUID for the Gallery's binary, so a new build never shows an old picture; other builds' folders are removed on launch. Reads run one at a time off the main thread and skip cards that have gone.
- **Swapped in when still.** While Browse or See All scrolls, new pictures (drawn or from disk) wait until it has been still for 150 ms; pictures already in memory show at once. Drawing during a scroll made it stutter, and a card swapping its placeholder for a picture while the lazy grid moved held the main thread for 2.6 s.
- **Sized for cards.** Cards draw at 1.5×, the stage at 2×; a picture is framed by the size asked for, not its pixels.
- **Printing while waiting.** Each card's frame prints itself in (`PrintingPlaceholder`, about 28 pt a layer) until its picture arrives.

### Measuring
`Gallery/Sources/Shell/GalleryPerformance.swift` marks `OSSignposter` intervals (Instruments' Points of Interest: `Launch`, from the process starting to Browse's first frame; `Render`, each picture drawn; `Scroll`) and logs each number. Launch with `-GalleryMeasureScroll` and Browse scrolls itself to its end at a steady flick (a fifth of a screen every 50 ms, 73 steps), then logs how long it took, when the last card's picture arrived, and its frames over 50 ms. On a booted simulator, with a Release build:
```bash
xcrun simctl launch booted app.thingforge.gallery -GalleryMeasureScroll
```
```bash
xcrun simctl spawn booted log show --last 1m --predicate 'subsystem == "app.thingforge.gallery" AND category == "Performance"'
```

### Numbers
Release build, iPhone 18 Pro Max simulator (iOS 27.2) on the development Mac, 70 entries, 2026-12-15. Four launches each: the first after installing the build (no pictures on disk), then three more. Times are from the process starting.

| | Before | After |
|---|---|---|
| Process start to the app's code (simulator start-up, before `main`) | 1.6–1.8 s | 1.5–1.8 s |
| `main` to Browse's first frame | 0.64–0.78 s | 0.65–0.71 s (1.04 s on the first launch of a build) |
| First screen of cards with pictures | 3.3–3.7 s | 3.7 s on the first launch of a build; 2.5–2.7 s after (from disk) |
| Main thread per picture drawn | 60–95 ms | 30–50 ms |
| Scroll to the end: time for 73 steps planned at 3.7 s | 6.4–7.1 s | 5.0–5.2 s |
| Scroll: last card's picture arrived | 7.1–7.9 s | 6.1 s first launch; 5.1–5.3 s after |
| Scroll: frames over 50 ms / longest | 53–60 / 196–439 ms | 35–45 / 127–255 ms |
| Pictures drawn during the scroll | 55 (every card passed) | 11, with 44 dropped (first launch); none after |

The blank window at launch is mostly the time before the Gallery's own code runs: on the simulator about 1.6 s passes between the process starting and `main`, with only system frameworks linked, so it's the simulator's start-up and isn't ours to cut (a device is faster). From `main`, Browse draws its first frame in about 0.7 s (the registry takes 5 ms and TipKit's setup returns at once); the cards then print themselves in instead of waiting as blank spinners, and on a second launch their pictures come from disk within half a second. Still to look at with Instruments on a device: the 0.25 s between Browse's body and its first cards appearing, and the frames over 50 ms left during the scroll, which come from laying out each new row of cards.

## Built to last
The kit composes Apple's parts and copies none of Apple's sizes, so when iOS restyles its controls the Gallery and the app follow. Each API likely to change sits behind one wrapper in `Packages/ForgeUI/Sources/ForgeUI/Kit/Adaptations.swift` (the tab bar's minimizing and accessory, Search in its own circle, sticky bars, the adaptive panel, zoom transitions, the tabs picker style). Deprecations are errors in ForgeUI (`treatWarning("DeprecatedDeclaration", as: .error)`) and the Gallery (`-Werror DeprecatedDeclaration`), so a new SDK's show up at once. Each June, run the Gallery's snapshots on the new iOS beta's simulator and accept, fix or adopt each difference (Phase 0c writes the pass down).

## What comes next
- **0b:** the System and Thingforge themes and two or three complexions as switches; the sixteen starter pattern families; the nine scenes; the symbol language and our custom symbols; the overlay study.
- **0c:** accessibility audits, contrast and stress checks, and interaction tests generated from the registry; contact sheets on demand; a fast Gallery CI job.
