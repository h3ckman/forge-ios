# The Gallery

**Status:** Current ([#233](https://github.com/h3ckman/forge-ios/issues/233), [#234](https://github.com/h3ckman/forge-ios/issues/234)) · **Updated:** 2026-12-18 · **Part of:** forge D-63

The Gallery is a small app in this repo that shows everything Thingforge's screens are built from:
- iOS's own controls, as Apple ships them (the **native** entries);
- our kit: components and patterns in `Packages/ForgeUI` (the **kit** entries);
- **scenes** that combine them with live sample data;
- the **foundations**: color, type, spacing and shapes, symbols, motion, haptics, glass.

It's where a session looks before it builds a screen, where Alex reviews the look, and where the tests get their cases. It shows the code that ships, so there's one source of truth. The rules every entry follows are [`conventions/ui.md`](../conventions/ui.md), bundled into the app and shown on its Rules tab.

## Kit first
A screen is built only from kit pieces (rule 2). When it needs something the kit lacks:
1. **Look** for it in the Gallery.
2. **Add it to the kit first:** in `Packages/ForgeUI/Sources/ForgeUI/Kit/`, taking plain values (never app models), then a Gallery entry with sample data, its variants, every state, the rules it follows and its snapshots. When it's a native control with another look, it's a style on iOS's own control, named and placed as rule 49 and [`components.md`](components.md#styles-extending-ios-s-own-controls-ui-49) say (the shared ones are in `Kit/Styles/`, each with an entry).
3. **Build** the screen from kit pieces, with no one-off styling.
4. **Review:** the PR shows the Gallery's snapshot differences and the screen's images.

## Running it
- **Simulator:** open `Forge.xcodeproj`, pick the **Gallery** scheme and any iPhone or iPad simulator, and Run. Or from a terminal:
  ```bash
  xcodebuild -project Forge.xcodeproj -scheme Gallery -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' build
  ```
  It depends only on ForgeUI and ForgeTokens, so it builds without SlicerKit's engine.
- **Metal toolchain:** the shader entries compile a `.metal` file, which needs Apple's Metal toolchain, a separate download since Xcode 26. Run `xcodebuild -downloadComponent MetalToolchain` once per Mac; CI's macOS jobs do the same. In Claude Code, a plain `xcodebuild` (no `cd` before it, no redirect after it) runs outside the sandbox and finds the toolchain.
- **iPhone or iPad:** the Gallery signs with the same gitignored `Config/Signing.local.xcconfig` as the app (copy the `.example` and set your Team ID). Its bundle id is `$(FORGE_BUNDLE_PREFIX).gallery`, so a free personal team spends one more App ID on it. Pick your device in Xcode's run destination and Run.
- **Crash dialogs:** a crash in a simulator raises a macOS dialog; the README's [*Build and run*](../../README.md#build-and-run), step 4, says how to turn them off on your Mac.
- It needs no printer, account, network or app data: its sample data is inside it, made up and ours.

### Launch flags
Launch arguments open the Gallery straight on a look, for UI tests, quick looks from a terminal and [`tools/gallery-looks`](../../tools/gallery-looks/README.md), which takes pictures and contact sheets with them. They're read by `GalleryLaunch` (`Gallery/Sources/Shell/GalleryLaunch.swift`):

| Flag | Opens |
|---|---|
| `-GalleryOpenEntry <id>` | The entry's page on Browse, with no What's New |
| `-GalleryVariant <id>`, `-GalleryState <state>` | That variant and state of it (`full`, `empty`, `loading`, `error`, `disabled`); an unknown one keeps the default |
| `-GalleryBackdrop <kind>` | The stage on that backdrop (`plain`, `grouped`, `photo`, `darkPhoto`, `busyTexture`, `cameraFeed`, `plate`) |
| `-GalleryTryIt` | A whole-screen entry running live, as Try It runs it |
| `-GalleryControl <id>=<value>` | One of the entry's controls set as the Controls panel would (a choice's option, `true` or `false`, a count), for that launch only; repeat it for each control. An unknown id or value keeps the default: `-GalleryControl "feed=Dim Room"` |
| `-GalleryOpenScene <id>`, `-GallerySceneStep <step>` | The scene running full screen, at a step where it has steps (First Launch: `welcome`, `notifications`, `library`; a scene reads `\.sceneLaunchStep`) |
| `-GalleryHideTips` | The Gallery's own tips (Tune's and the entry toolbar's) hidden for that launch; tips that entries show stay |
| `-GalleryListEntries <file>` | Writes the registry (ids, groups, variants, states, platforms, stage) as JSON to the app's Documents folder, and quits |
| `-ForgeMotionSpeed 0` | Our animations finished at once |

Tune's switches need no flag of ours: they're `UserDefaults` keys, so `-environment.<key> <value>` sets one for that launch (UserDefaults' argument domain), with `GallerySettings`' raw values: `-environment.appearance dark`, `-environment.theme system`, `-environment.textSize accessibility5`, `-environment.contrast increased`, `-environment.direction rightToLeft`, `-environment.stageWidth compact`. They last for that launch only, until a switch is changed in Tune, which saves every switch, those included. For example:
```bash
xcrun simctl launch booted app.thingforge.gallery -GalleryOpenEntry native.glass-effect -GalleryVariant clear -GalleryBackdrop photo -environment.appearance dark
```

## What's in it
- **The shell:** Browse · Scenes · Foundations · Rules, and Search in its own circle (`Tab(role: .search)` on a searchable `TabView` with ForgeUI's `searchTabInOwnCircle()`; in iOS 27 the search tab otherwise sits in the capsule). On iPad the tabs become a sidebar (`.sidebarAdaptable`) that lists Browse's groups. On iPhone the bar minimizes as you scroll.
- **The Tune bar** sits in the tab bar's bottom accessory: it shows the switches that differ from the device ("Dark · Thingforge · AX2 · °F · Busy") and opens **Tune**, the sheet that tunes the app live, with the page's own switches on top ([below](#tune)). Its wrench wiggles once when a switch changes, breathes while anything differs from the device, and wiggles while the first tip points at it (ForgeUI's `AccessoryStatus.Attention`), all at the Gallery's motion speed and still when motion is reduced.
- **Browse:** a large "Gallery" with a count, the horizontal menu (All · Native · Components · Patterns · Scenes · Drafts) stuck under the bar, the nested View menu, Pinned, then one section per group with See All, each showing whole rows. Each card is a `NavigationLink` with ForgeUI's `.buttonStyle(.card)` (`docs/ui/components.md`, Cards). Long-press a card for a larger live preview, Pin, Copy Code and Show Rules (a browse sheet that closes with its X).
  - **The View menu** is a More button (`ellipsis`, labeled View, with a badge counting the filters that are on). As in Photos and Files, one menu holds how the page looks and what it shows: Zoom Out · Zoom In (a `ControlGroup` that keeps the menu open), Show As (Grid or List), Sort By, Thumbnails, Filter, Pinned Only, What's New, and Appearance: Card Style (None, Border, Shadow, or Border and Shadow, set on the page with `.cardEdge(_:)`) and Background (Plain, Grouped or Tinted; the page sets its `backgroundStyle` to the card color that goes with it). Pinching the grid zooms it too. Show As, Sort By, Thumbnails, Edge to Edge, Appearance and the zoom are remembered (`GalleryLibrary`). Browse keeps its own menu rather than ForgeUI's `CollectionViewMenu`, which has no zoom group that stays open, no Thumbnails, Pinned Only or What's New.
  - **The grid** (`BrowseGrid`) holds the cards per row the zoom asks for: 1–3 in a compact-width window (2 by default), 2–8 in a regular one (4), each remembered apart. A row holds fewer when its cards would be narrower than 110 pt, which grows with the text size, so at AX3 iPhone shows one column. Cards sit `Tokens.Spacing.m` apart at every width. Every card's picture is 4:3 and every card in a row is the same height (the card takes its row's height, marks at the bottom).
  - **The list** (Show As List) is a `List`: Pinned, then one `Section` per group with its count and See All (one section for the other sorts), rows with the system's chevron.
  - **Thumbnails:** Smart Crop (the default), Fill, Fit or None, for cards, list rows and Pinned. Smart Crop fills the picture with the entry's focus: a part marked with `.cardFocus(_:)` (its alignment picks the side of a part bigger than the card, `.bottom` for a tab bar), else the entry itself on an inline stage, else the top of a stage it fills. The crop is never narrower than the card's picture, so nothing shows above its actual size. Fill shows as much of the picture as fills the card, without enlarging it, placed on the same focus; Fit shows the whole picture on the entry's backdrop; None makes text cards. **Edge to Edge** (in the Thumbnails menu, off by default) runs the picture to the card's top and sides, clipped by its corners, as App Store cards do.
- **Search:** scopes (All · Native · Kit · Scenes · Rules), tokens (`group:`, `status:`, `layer:`, `rule:`; type `rule:7` and a space), recent searches and suggestions, results grouped by layer with the matching words highlighted.
- **The entry page:** the live stage over a backdrop (Plain, Grouped, Photo, Dark Photo, Busy Texture), variants in the horizontal menu (an iPad- or iPhone-only variant shows the device's symbol, and a variant's note sits under the stage), states as tabs, the entry's controls in a column on the trailing side on iPad (a sheet on iPhone), and Replay and Controls in the toolbar, with Pin, Compare (System beside Thingforge, or Light beside Dark), Share, the backdrop and Try It in its More menu, so the title keeps its room on iPhone and nothing important overflows beside iPad's floating tab bar. A one-time tip (`EntryToolbarTip`) explains the toolbar. The Controls panel's Size section sets an inline entry's control size (mini to extra large), a width and height whose ranges go past sensible on purpose, padding and scroll margins, with Stress to break it and Reset; it also picks the backdrop. Forms and lists fill the stage edge to edge on iPhone (`.fill`), with iOS's own section insets and rounded corners over the grouped backdrop. About lists when to use it and when not, its rules as chips, where it's used, what it's built from, how it moves, its code with Copy, its checks and its history.
- **Try It:** whole-screen entries (tab bars, split views, navigation, presentations) show on cards and the stage as a picture drawn in a window of their own: live inside the Gallery's own navigation, their bars and titles would join the Gallery's and break its navigation. A large glass **Try It** button sits on the picture, and the whole stage runs the entry live in a sheet at full height (page-sized on iPad), growing out of the stage with a zoom transition (`zoomSource`/`zoomTransition`) and shrinking back on close. The sheet's grabber, a swipe down or Escape closes it, so no button of the Gallery's sits over the entry's own bars. The Gallery's Tune bar stays on its own tab bar there (`withoutGalleryAccessory()`): a tab bar's bottom accessory otherwise reaches every `TabView` below it, and would cover an entry's own bottom strip. A scene runs full screen under the Gallery's floating control (`RunnerControl`), a harness piece rather than kit: Apple's `Menu` behind a small glass circle, in a corner container of ours (`RunnerControlHost`). The menu has the scene's name as its title, Tune, Move to (the other corners, named Top Left and so on as they look in either layout direction) and Close Scene; the system gives it its morph, its Dynamic Type, its placement from any corner and its VoiceOver, Switch Control and Full Keyboard Access. The container is ours because Apple has no floating control: a child `UIHostingController` over the scene whose view takes touches only inside the circle, so the scene's bars and search never take them and everywhere else reaches the scene, while the scene's own sheets, covers and alerts still present above it. Its SwiftUI environment is apart from the scene's, so the Gallery's switches are applied to it again. The circle sits in the top trailing corner below the bar's row of buttons, fades after a few seconds, opens with one tap even while faded, and drags to any corner, which it keeps (`@AppStorage`, `UserDefaults` like `GallerySettings`). Its symbol fills while Tune differs from the device. It never fades under VoiceOver or Switch Control, offers Close, Tune and the corner moves as actions, and Escape closes the scene. `TryItPreference` (in the environment, stored in `UserDefaults`) offers three ways: Try It (the default), Corner button (a small glass button in the stage's corner), or Open directly (opening the entry from a card runs it in Full Screen at once, sliding up; closing it shows the entry page), and a Zoom from the stage switch. `TryItSettingsSection` shows both in Settings.
- **What's New** lists the entries added since you last opened the Gallery; the first tip points at the Tune bar.
- **Launch arguments:** [Launch flags](#launch-flags) lists them.

## Tune
The Tune bar opens it, from every tab. Its name and symbol are two constants beside each other, `EnvironmentSheet.title` ("Tune") and `EnvironmentSheet.systemImage` (`wrench.adjustable.fill`): the bar, the sheet's title, the first tip and the accessibility labels all read them, so a rename or a new symbol is one line in the app (and this page). The bar shows the outline `wrench.adjustable` while every switch matches the device and the fill only while one differs (`GallerySettings.isDevice`), so the symbol itself says something changed even when Reduce Motion stops its breathing. Its files are in `Gallery/Sources/Environment/`.

Every switch applies live to every page, entry and sheet, remembers its value (`UserDefaults`, `environment.<name>`), shows in the bar's summary when it differs from the device, and goes back with **Reset to Device**. SwiftUI's environment carries most of them; Contrast, Text size and Direction also go on the window scenes' trait overrides so the bars and presentations UIKit draws follow (`ApplyEnvironment.swift`). Theme and Appearance reach the app through ForgeUI's `.appAppearance(_:)` at the root, which sets the window's tint and light or dark too (rule 53).

| Switch | Values | What it changes |
|---|---|---|
| Appearance | Light · Dark · Device | The color scheme. |
| Theme | System · Thingforge | Thingforge is the app as it ships (the asset catalog's ember accent); System tints everything in iOS's blue ([below](#themes)). Switching changes only the colors: the page, its scroll position and every entry's state stay (rule 53). |
| Text size | Device, or any of the twelve | Dynamic Type, in SwiftUI and UIKit. |
| Contrast | Device · Standard · Increased | Increased Contrast. |
| Direction | Device · Left to right · Right to left | The layout direction; Arabic sample text flips it on its own. |
| Language | English · Long · Pseudo · Arabic | Sample words only (`context.text`), never the Gallery's chrome. |
| Width | Full · Compact · Regular (iPad) | The stage's width, to see an entry's narrower layouts. |
| Sample data | Empty · Typical · Busy | How much sample data there is: none, as written, or more than fits (24 printers, 60 models), with longer names. |
| Offline | On · Off | Every sample printer unreachable, so entries show their offline state. |
| Length | mm · in | Lengths entries show through `context.length(_:)`. |
| Temperature | °C · °F | Temperatures entries show through `context.temperature(_:)`. |
| Region formats | Device · United States · United Kingdom · Germany · India | `\.locale`: numbers, dates and times (12- or 24-hour, day or month first, decimal comma, lakh grouping), apart from the sample language. Each region is English-language, so the Gallery's words never change. |
| Color vision | None · Grayscale | The whole window in luminance only (`grayscale(_:)`), to check that color is never the only cue (rule 42). |
| Motion | Speed (Slow to 2×) · Reduced | Our own animations; native motion follows the device. |

Reduce Transparency and Bold Text come only from the device's Settings, and the sheet says so.

Color vision is Grayscale only, on SwiftUI's public `grayscale(_:)`, applied as an amount so switching keeps every page's state. Sheets, alerts and dialogs that entries present, and the keyboard, aren't filtered, being windows and presentations of their own; Tune and the full-height Try It sheet filter themselves. Protanopia, deuteranopia and tritanopia aren't simulated: SwiftUI has no public color-matrix filter that reaches UIKit-backed views (lists, bars, text fields), and private API is out (rules 13 and 52).
- **To check an app's colors today,** use the device's Color Filters (Settings › Accessibility › Display & Text Size › Color Filters: Grayscale, Red/Green, Green/Red and Blue/Yellow), which Apple's [accessibility testing guide](https://developer.apple.com/documentation/accessibility/performing-accessibility-testing-for-your-app) lists among the settings to test with. They're corrective, made to help someone tell colors apart ([Apple Support](https://support.apple.com/en-us/111773)), so they show that a page still works rather than what someone sees. Xcode's [Environment Overrides](https://developer.apple.com/documentation/xcode/diagnosing-issues-in-the-appearance-of-your-running-app) have an Accessibility section; Apple's page names Increase Contrast, Reduce Motion and Smart Invert, and no color filter.
- **Simulating them properly,** with public API only, is h3ckman/forge-ios#278: a Metal [`colorEffect`](https://developer.apple.com/documentation/swiftui/view/coloreffect(_:isenabled:)) on a stage of SwiftUI-only content (views backed by UIKit may not render into the filtered layer and show a placeholder instead), or Core Image's [`CIColorMatrix`](https://developer.apple.com/documentation/coreimage/cicolormatrix) on a rendered snapshot, in linear RGB.

### Themes
Thingforge's theming is iOS's own (Alex, 2026-12-15: "go native"), and ForgeUI carries no theme object:
- **The accent** is the app's AccentColor in its asset catalog, forge's `color.accent` (ember). `forge-tokens` writes the color set for the app and the Gallery (`App/Sources/Assets.xcassets`, `Gallery/Sources/Assets.xcassets`) with the Swift tokens, and its `--check` compares them. iOS gives it to every control as the tint, and leaves switches green and tips' images in the accent by itself (checked in the Simulator), so nothing in the kit sets a tint.
- **iOS's own colors** for text, backgrounds and separators.
- **Product colors** straight from ForgeTokens: printer and job states (`Tokens.Color.Printer`, `Tokens.Color.Job`, and `PrinterStateBadge.State.color`), chart series (`Tokens.Color.Data.all`) and the heat scale (ForgeUI's `HeatScale`). A printer's personal color is a value saved with the printer.
- **Type** is iOS's text styles. Kit text names its role with `textRole(_:)`, so the Type lab can try changes; with no override it's the text style as designed.

The Gallery keeps its comparisons, in the Gallery target only (`Gallery/Sources/Environment/GalleryLook.swift`):
- **Theme:** Thingforge is the app as it ships; System sets iOS's blue as the tint, to see each control as iOS draws it. A tint override also turns switches, which is accepted there.
- **Ember was picked** at checkpoint 0b ([#256](https://github.com/h3ckman/forge-ios/issues/256)): Thingforge's ember is the app's AccentColor, and the other complexion candidates, Steel and Bronze, are deleted.
- Pictures on cards, Compare's two sides, the contact sheets and the snapshot tests draw in a `GalleryLook`, so they match what the switches show. Settings › Developer › Contact Sheets exports one sheet per group, with every entry's default variant.

### How entries read them
Entries take everything from their `EntryContext`, so the snapshot tests, which build contexts with the defaults, never depend on the sheet:
- `context.text(_:long:)`: the sample language, and Long text under Busy until the Text control is changed.
- `context.sampleDensity` and `context.itemCount`: the Items control follows the density until it's changed (none for Empty, 50 for Busy, the control's default for Typical).
- `context.printers`, `context.models`, `context.filaments`, `context.prints`: `Samples`' lists sized for the density, the printers offline under Offline (`Samples.printers(_:)` and its siblings). Use them instead of `Samples.printers` where an entry lists sample data.
- `context.isOffline`: show the entry's offline state.
- `context.temperature(215)`, `context.length(0.2)`, `context.number(_:)`, `context.date("2026-12-12")`: values in the chosen units and region, formatted with `Measurement` and format styles.

Views that aren't entries (the foundations, the sheet itself) read `\.sampleConditions`; anything formatted with a format style follows `\.locale` by itself.

### On This Page
The top of the sheet holds the switches of the page you're on. A page publishes them with `.pageControls`, while it's on screen:
```swift
.pageControls("Glass") {
    Picker("Backdrop", selection: $backdrop) { ForEach(BackdropKind.allCases) { Text($0.name).tag($0) } }
    Toggle("Together", isOn: $together)
}
```
The controls are drawn in the sheet's form, bound to the page's own state, and change the page live (`PageControls.swift`: an `@Observable` registry in the environment, written to on appear and disappear). The page that appeared last wins, so a pushed page hides its parent's switches until it's popped; a page that publishes nothing leaves the section out.

| Page | On This Page |
|---|---|
| Foundations › Color | Roles (a group or All) · Below the pass mark only |
| Foundations › Type | Sample size (Current Size or any of the twelve) |
| Foundations › Spacing and Shapes | Concentric gap |
| Foundations › Symbols | Play All · Fan speed · Variable value · Variable mode |
| Foundations › Motion | Show the Reduce Motion versions · Play All |
| Foundations › Glass | Backdrop · Together · Unite the first two · Gap |
| Rules | Topic |

The Symbols page's Draw effects (`.drawOn`, the draw variable mode) play only on Apple's symbols: our custom symbols use template v5.0, with no Draw annotations ([UI-37](../conventions/ui-style.md#37-our-symbols-are-ours)).

The entry page's backdrop and size controls belong there too. In `EntryPage`'s body, beside its other modifiers:
```swift
.pageControls(entry.name) {
    Picker("Backdrop", selection: $backdrop) {
        ForEach(BackdropKind.allCases) { Text($0.name).tag($0) }
    }
    if !entry.stage.isScreen {
        Picker("Control size", selection: $sizing.size) {
            ForEach(StageSizing.Size.allCases) { Text($0.name).tag($0) }
        }
        Button("Stress", systemImage: "bolt") { sizing = .stress }
        Button("Reset Size", systemImage: "arrow.counterclockwise") { sizing = StageSizing() }
            .disabled(sizing.isDesigned)
    }
}
```

## The registry
`Gallery/Sources/Registry/` holds the one list. Each entry is declared once, as a `GalleryEntry` in its group's file under `Gallery/Sources/Entries/` (native entries in `Native/<Group>.swift`, kit entries in `Kit/`), and `Registry.all` gathers the groups. An entry declares:
- `id` (`native.toggles`, `kit.horizontal-menu`; stable forever), `name`, one-line `summary`, `group`, `layer`, `status`, `platforms`;
- its `variants` and `states` (the first of each is the default, shown on its card);
- its `controls` (`EntryControl`: toggles, choices, counts, and the shared Text length and Items);
- the `rules` it follows (numbers in `conventions/ui.md`), what it's `builtFrom`, the app screens it's `usedIn`;
- `whenToUse`, `whenNotToUse`, `motion` (how it appears and leaves, and its Reduce Motion version), and a code `snippet`;
- its `stage` (`.inline(minHeight:)` for a control, padded and centered; `.fill(minHeight:)` for a `Form` or `List`, unpadded, edge to edge on iPhone, its scroll background hidden; `.screen` for a whole screen or anything that presents) and default `backdrop`;
- a variant's `platforms` (one platform's variant is drawn in that platform's window on either device and snapshotted in its environment) and `note` (a line under the stage for what the variant can't show by itself);
- the `view`, built from an `EntryContext`: the variant, the state, the controls' values, the sample language and the sample data's conditions (`SampleConditions`: density, units, region, Offline). Sample words go through `context.text("…")` so the Language switch reaches them, sample data comes from `context.printers` and its siblings, and measurements from `context.temperature(_:)` and `context.length(_:)` ([the sheet's switches](#how-entries-read-them)); identifiers come from `context.id("part")`.

Browse, Search, the entry pages, the snapshot matrix and the accessibility identifiers (`GalleryID`) are generated from this list; the accessibility audits and UI tests will be too, at the polish pass's final gate ([`roadmap.md`](../roadmap.md), 0d).

## Adding an entry
1. Native: add a `static let` `GalleryEntry` to its group's file in `Gallery/Sources/Entries/Native/` and put it in the group's `all`. A family that would crowd its group's file gets a file and an enum of its own, added to `Registry.all` beside its group (`Effects.swift` and `ChartComposites.swift`; an effect's Metal shaders sit in a folder beside it). Kit: add the piece to `Packages/ForgeUI/Sources/ForgeUI/Kit/` first, then its entry in `Gallery/Sources/Entries/Kit/`.
2. Draw it as a `private struct` view taking the `EntryContext`. A native entry is never restyled beyond what the theme sets (rule 1): never set its tint, fonts or colors. A form or list uses `stage: .fill` and gets its height on the stage from `formsStageHeight(_:)`; leave its insets and background to iOS.
3. Something that presents (a sheet, alert, popover) uses `stage: .screen`, keeps a button on the stage that presents it, and also presents on appearing when `\.presentsOnAppear` is true (the stage and snapshots, not cards).
4. Cite at least one rule. Run the Gallery's tests: `RegistryTests` checks ids, rules, variants and states; the snapshot suite records the new entry's pictures on its first run. Look at each and commit them.

## The matrix
`GallerySnapshotTests` draws every native and kit entry from the registry, with the shared helper in `TestSupport/Snapshot.swift` ([`snapshot-tests.md`](snapshot-tests.md)):

| Environment | Name | Draws |
|---|---|---|
| iPhone, Light, System theme | `iphone-light-system` | The default variant and state, then every other variant and every other state |
| iPhone, Dark, Thingforge | `iphone-dark` | The default variant and state |
| iPad, Light, Thingforge | `ipad-light` | The default variant and state of entries whose layout branches at the regular width; every picture of iPad-only entries and variants |

Each picture is kept only where it can catch something the others can't (Alex, 2026-12-15). An entry goes on iPad when its layout branches at the regular width, marked `branchesAtRegularWidth: true` in the registry: a size-class or `workspaceLayout` branch, a split view, sidebar or inspector, or a presentation that adapts (a sheet that's a form sheet on iPad, a popover that's a sheet on iPhone). Everything else draws the same at both widths, so its iPhone pictures cover it. `accessibility3` text and Increased Contrast aren't committed: they're drawn on demand at the polish pass's final gate. `GallerySnapshotReferenceTests` fails on any reference the matrix doesn't draw, so a removed entry, variant or state takes its pictures with it; it runs in the `Unit` plan too.

iPad-only entries take the iPad environment for their variants and states, and a variant for one platform takes that platform's (Split view's column variants are iPad-only, its On iPhone variant iPhone-only). A variant whose first frame UIKit animates on its own is left out with `snapshotted: false` and a comment saying why: Tab bar's Minimized, which opens on Library while the tab bar's selection slides there from the first tab, and the inline and compact Photos pickers, which iOS's Photos process fills in on its own schedule. For the same reason the Files importer isn't presented under the tests: its snapshots show the page; and the Photos sheet presents a stand-in for iOS's picker (`\.isGallerySnapshot`), since iOS draws its picker out of process, with a first-run banner on a new simulator ([#381](https://github.com/h3ckman/forge-ios/issues/381)). One case is left out of the matrix altogether until iOS draws it the same way every run: the toolbar's confirmation dialog, which lands at the top left in about half the runs (`GallerySnapshotTests.unsettled`, [#444](https://github.com/h3ckman/forge-ios/issues/444)); its reference stays, as the anchored picture a person sees. Before drawing, the helper waits until what an entry presents has arrived and nothing in the window is still animating (an alert's dimming and the page's dimmed tint finish after its transition), and a little longer while nothing is presented yet, since a slow runner can start a presentation late. A whole-screen entry draws at the device's window size; any other entry at its stage's size (`onStage(_:)`: an inline entry padded, a filling one with its scroll background hidden), as tall as it wants to be. The matrix draws at 1× (the app's references are 2×), to keep its hundreds of pictures small. Entries that would focus a field on appearing don't under the tests (`\.isGallerySnapshot`), since a keyboard can't be drawn into a snapshot. References are `Gallery/Tests/Snapshots/<entry>--<variant>--<state>--<environment>.png`, recorded on the iPhone 18 Pro Max simulator like the app's. The full text-size sweep is drawn on demand and not committed (the polish pass's final gate).

Run the Gallery's tests alone with the Gallery scheme (its plan is `Gallery.xctestplan`):
```bash
xcodebuild test -project Forge.xcodeproj -scheme Gallery -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' ARCHS=arm64
```
To draw only some entries, in matrix order, name them in the `GALLERY_SNAPSHOT_ONLY` build setting, which `Gallery.xctestplan` passes to the tests (left empty, the whole matrix runs):
```bash
xcodebuild test -project Forge.xcodeproj -scheme Gallery -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' ARCHS=arm64 GALLERY_SNAPSHOT_ONLY=native.popover,native.alerts
```
The cards, for example, are `GALLERY_SNAPSHOT_ONLY=kit.card`, the kit's card entry: both containers, each edge, and the loading, disabled, error and selecting states.

The `Forge` plan includes `GalleryTests` too, and the `Unit` plan skips `GallerySnapshotTests` like the app's snapshot suites. On CI only the weekly run on `main` and a `full` dispatch of `apple.yml` draw the matrix; pull requests skip it ([`snapshot-tests.md`](snapshot-tests.md), [#345](https://github.com/h3ckman/forge-ios/issues/345)), so run it locally when a change touches the kit or the Gallery.

## Performance
Every card on Browse, Search and See All is a picture of its entry drawn in an offscreen window (`Gallery/Sources/EntryPage/ScreenPicture.swift`, `ScreenRenderer`), since live entries carry navigation stacks of their own. Drawing one costs the main thread, so the renderer works to keep that cost off the screen the person is looking at:
- **Nothing before the first frame.** A visible window, even one behind the app, is laid out in the same commit as the app's own window; the first card's window used to hold Browse's first frame back by about 220 ms. The renderer now waits for the app's first frame (two display-link ticks) before opening any.
- **Visible first, and only while needed.** Three windows at once, so their 200 ms waits for layout overlap; the newest request goes first, since the cards the lazy grid made last are the ones on screen; a card that leaves the screen before its turn is dropped, and one cut short mid-draw isn't kept.
- **Kept.** In memory under a 96 MB budget (`NSCache`, which also lets go under memory pressure), and on disk as HEIC in `Caches/GalleryPictures/<build>/`, keyed by entry, variant, state, control values, sample language, appearance, contrast, bold text, text size, Reduce Motion, direction, the theme's tint, size, scale and framing. `<build>` is the linker's UUID for the Gallery's binary, so a new build never shows an old picture; other builds' folders are removed on launch. Reads run one at a time off the main thread and skip cards that have gone.
- **Swapped in when still.** While Browse or See All scrolls, new pictures (drawn or from disk) wait until it has been still for 150 ms; pictures already in memory show at once. Drawing during a scroll made it stutter, and a card swapping its placeholder for a picture while the lazy grid moved held the main thread for 2.6 s.
- **Sized for cards.** A card's picture is drawn already framed (`PictureFraming`): the window is laid out, the region Smart Crop, Fill or Fit asks for is found from that layout (`PictureFocus`), and only that region is drawn, at the card's size in points (its width rounded to 10) and the screen's scale. The framing and size join the key. The long-press preview draws the whole picture at 1.5×, the stage at 2×; a picture is framed by the size asked for, not its pixels.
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
The kit composes Apple's parts and copies none of Apple's sizes, so when iOS restyles its controls the Gallery and the app follow. Each API likely to change sits behind one wrapper in `Packages/ForgeUI/Sources/ForgeUI/Kit/Adaptations.swift` (the tab bar's minimizing and accessory, Search in its own circle, sticky bars and their spacing, the adaptive panel, zoom transitions, a tip for the toolbar, the tabs picker style). Deprecations are errors in ForgeUI (`treatWarning("DeprecatedDeclaration", as: .error)`) and the Gallery (`-Werror DeprecatedDeclaration`), so a new SDK's hard deprecations show up at once. Most of Apple's are soft, which the compiler doesn't flag; the spelling lint (`SourceLintTests`) catches those ([SWIFTUI-17](../conventions/swiftui.md#17-never-a-spelling-from-the-left-column)). Each June, [the yearly iOS pass](#the-yearly-ios-pass) checks the kit against the new iOS.

### The yearly iOS pass
When the new iOS beta ships in June:
1. Build ForgeUI and the Gallery with the new Xcode beta. Each new hard deprecation fails the build. Soft ones don't: search the SDK's `.swiftinterface` files for `deprecated: 100000`, add each new one to the spelling lint, move to today's spelling, and note it in SWIFTUI-17's table ([`conventions/swiftui.md`](../conventions/swiftui.md#spellings)).
2. Run the Gallery's snapshot matrix ([the matrix](#the-matrix)) on the new iOS beta's simulator. The differences show everything iOS changed, in one place.
3. Take each difference as one of:
   - **accepted:** Apple restyled it; record the new references;
   - **fixed:** our pattern broke; fix it in ForgeUI or the entry;
   - **adopted:** a new native control does what our pattern did; switch the pattern to it behind the same API, so screens don't change.
4. Look through the new SDK for controls and styles the kit could adopt, and file each as an issue.
5. Record what was accepted, fixed and adopted in the pass's issue, and open next June's.

Most entries should need nothing. The first pass is the iOS 28 beta, in June 2027 (h3ckman/forge-ios#257).

## Checks
`GalleryTests` scans the source of ForgeUI and the Gallery in seconds, so a slip fails the `Unit` plan that every session and CI run:
- **`SourceLintTests.noOldSpellings`:** no `.foregroundColor(`, view `.cornerRadius(`, `Section(header:`, `.navigationBarLeading` or `.navigationBarTrailing`, `SwitchToggleStyle(tint:`, or a `NavigationLink` whose `destination:` is a view rather than a closure (forge `docs/plans/ui-overhaul/phase-0/conventions.md`, C6; the fixes are SWIFTUI-17's table, [`conventions/swiftui.md`](../conventions/swiftui.md#spellings)).
- **`SourceLintTests.noLiterals`:** no color from components (`Color(red:`, `Color(hue:`, `Color(white:` with a number, `UIColor(red:`), hex or color literals ([UI-31](../conventions/ui-style.md#31-roles-not-values)), and no font of a fixed point size (`.system(size: 17)`, or a spacing token used as one, [UI-35](../conventions/ui-style.md#35-text-styles-only)).
- **`SourceLintTests.noNilTintBelowTheRoot`:** no `.tint(nil)`, and no `?:` inside `.tint(…)` with `nil` on either side, below the root ([UI-53](../conventions/ui-style.md#53-appearance-changes-values-never-structure)).
- **`SourceLintTests.noPrivateAPI`:** no `._name` member after anything but `self`, no `_UI…`, `_NS…` or `_SwiftUI…` names, no `_printChanges()`, and no lookups of Apple's classes and keys by name ([UI-13](../conventions/ui-structure.md#13-built-to-last)).
- **`SourceLintTests.noMainQueue`:** no `DispatchQueue.main` but the exceptions that say why ([SWIFT-6](../conventions/swift.md#6-dispatchqueue-only-where-an-api-needs-one)).
- **`SourceLintTests.noVerbatimTextInTheKit`:** in ForgeUI, outside `#Preview` blocks and the DEBUG part of `#if DEBUG`, no `Text(verbatim: "…")` with letters, which skips the String Catalog ([SWIFT-8](../conventions/swift.md#8-the-english-text-is-the-key)).
- **`RegistryTests.everyPublicStyleHasAnEntry`:** every `public struct …: …Style` in ForgeUI is named, by type or short form (`.buttonStyle(.shutter)`), in some entry's `builtFrom` or `snippet` ([UI-49](../conventions/ui-structure.md#49-extend-a-native-control-before-building-one)).

The scans skip comments and keep string literals, so a snippet teaching an old spelling fails too. Each failure names `path:line`, the rule and the fix. Deliberate exceptions, such as painted art and sample filaments' own colors, are in `Gallery/Tests/LintAllowlist.swift`, each with its reason, by file and pattern; an entry that no longer matches fails, so the list only shrinks.

## What comes next
- **Baseline: finish** ([#326](https://github.com/h3ckman/forge-ios/issues/326)): each area seen live against the rules, the fixes, and Alex's call on the baseline.
- **Camera pieces** (overlays, controls, states and camera backdrops) follow [`plans/gallery-capture.md`](../plans/gallery-capture.md), with live capture in a separate Capture lab target so the Gallery keeps to ForgeUI and ForgeTokens.
- **The polish pass's final gate** (the roadmap's 0d): accessibility audits, contrast and stress checks, and interaction tests generated from the registry; a fast Gallery CI job. Contact sheets on demand are [`tools/gallery-looks`](../../tools/gallery-looks/README.md).
