# Shared components in SwiftUI

The specs (purpose, parts, behavior, states, accessibility) live in forge `design/components/`, one file per component, so Android builds the same thing natively. The design values come from forge `design/tokens/`. This page covers how forge-ios builds them: in `Packages/ForgeUI/Sources/ForgeUI/Components/`, each with previews at every layout class (compact, compact height, medium, expanded, large) and at a large accessibility text size ([forge-ios#25](https://github.com/h3ckman/forge-ios/issues/25)).

**Unity over customization:** use system SwiftUI controls wherever they fit (`Stepper`, `Toggle`, `ProgressView`, sheets, `.inspector`). A shared component exists only where every Forge app needs the same behavior. Keep `ForgeUI` thin.

| Component | Spec | SwiftUI | Used in |
|---|---|---|---|
| Printer-state badge | `printer-state-badge.md` | `PrinterStateBadge(.printing, detail: Text("62 %"))` | Not yet: the Printer header (follow-up) |
| Slice summary | `slice-summary.md` | `SliceSummary(.init(printTime:filamentGrams:layers:slicer:slicerVersion:warnings:))` | Workspace inspector |
| Number entry | `number-entry.md` | `NumberEntry(Text("Nozzle"), value: $t, in: 0...300, step: 5, unit: "°C")` | Not yet: temperatures, inspector numbers (follow-ups) |
| Hold-to-confirm button | `hold-to-confirm-button.md` | `Button(role: .destructive) { … } label: { Label("…", systemImage: "…") }.buttonStyle(.holdToConfirm(.ring))`; `HoldToConfirmButton(Text("…"), systemImage: "…", style: .ring, role: .destructive) { … }` is a thin wrapper over it | Printer tab emergency stop |
| Buttons by role | `buttons.md` | `.actionButton(.primary)` or `.secondary` on any `Button`, `Menu`, `NavigationLink` or `ShareLink`; other actions take no style | Every bordered button in the app |
| Empty state | `empty-state.md` | `ContentUnavailableView` with one `.actionButton(.primary)` and plain buttons | Every empty screen and pane |

**The kit (forge D-63):** from the polish pass on, every shared piece is a kit piece with a Gallery entry ([`gallery.md`](gallery.md)), and screens are built only from native controls and kit pieces ([`conventions/ui.md`](../conventions/ui.md) rule 2). Phase 0a added the pieces the Gallery is built from, in `Packages/ForgeUI/Sources/ForgeUI/Kit/`: `HorizontalMenu` (secondary navigation under a title), `CardMarks`, `AccessoryStatus` (the tab bar's bottom accessory), `SectionHeader` and `Shelf`, `IconTile` (full-color tiles), `WhatsNewSheet`, `CodeBlock`, `FilteredEmptyState`, `Backdrop` (plain, grouped, photo, dark photo, busy texture), `FlowLayout`, `PrintingPlaceholder` (below), `MotionPolicy` (`\.forgeMotion`: our animations' speed and Reduced, set once at the root with `motionPolicy(speed:reduced:)`; `-ForgeMotionSpeed 0` finishes them at once in UI tests) with `.paced(_:value:)`, `Spotlight` (`.spotlight(_:isPresented:nextTitle:doneTitle:scrim:fadesAfter:onEnd:)` with `.spotlightTarget(_:)` on each target: a tinted scrim with a concentric hole around one target at a time and a glass callout beside it; Next and Done, or a single stop that fades after a reading time and stays, with Done, while VoiceOver is on; a tap outside, Escape or VoiceOver's escape gesture dismisses; when it's right instead of a popover tip is [`conventions/ui.md`](../conventions/ui.md) rule 46), and `Adaptations.swift`, one wrapper per API likely to change (`minimizesTabBarOnScroll`, `statusAccessory`, `searchTabInOwnCircle`, `stickyBar`, `adaptivePanel`, `zoomSource`/`zoomTransition`, `toolbarTip`, `tabsPickerStyle`). Phase 0b grows the first five into pattern families. Deprecations are errors in ForgeUI.

**Buttons:** never `.buttonStyle(.bordered)`, `.borderedProminent` or `.controlSize` on a button in the app's screens: use `actionButton(_:fillsWidth:)`, which sets both. A bordered button at its own width is `.small`, the size `ContentUnavailableView` gives its actions, set on the button because pages would otherwise draw it regular. With `fillsWidth: true` (a phone's lead actions: Open on the Plate, Slice, Make It, the welcome's Continue) it stretches across its column (`buttonSizing(.flexible)`) at `.large` and keeps its label's icon (forge-ios#227). The exceptions in `buttons.md` (Liquid Glass over the camera, toolbars) keep the system styles directly. Tips: every tip is drawn by `CompactTipViewStyle`, set once at the root; no screen sets its own `tipViewStyle`.

**Loading in collections and tables: `PrintingPlaceholder`** (`Kit/PrintingPlaceholder.swift`, [`conventions/ui.md`](../conventions/ui.md) rule 47, Gallery entry `kit.printing-placeholder`). Printing in is our own loading look, a custom alternative to Apple's `.redacted(reason: .placeholder)`, which stays the default (native entries show only Apple's). How it's built: the item's redacted shapes, revealed by `Canvas` layers on a `TimelineView` clock. Why: it says the app is making something, where the still gray says only that something is coming. Use it wherever several items load at once: cards, rows, grids and charts. Each item keeps its place and prints itself in from the bottom, layer by layer, behind a small steel hot end; the newest layers glow ember (the accent) and cool to steel, as in the printed icon (forge `docs/research/printed-icon.md`). At the top the print holds, then starts again until the content arrives, which fades in where the print was.
- **On an item with a shape:** `.printingPlaceholder(isLoading: model == nil, in: .rect(cornerRadius: Tokens.Radius.l))` on the item laid out with sample content. It prints the item's own placeholder shapes (what `.redacted(reason: .placeholder)` draws), tinted, so nothing moves when the content replaces it.
- **An image or tile with no shape yet:** `PrintingPlaceholder(in: .rect(cornerRadius: Tokens.Radius.m))` in its frame.
- **Values only:** the outline `shape`, `layers` (12 by default; about 28 pt a layer reads well), and `progress` (a fraction) to freeze it: for a load whose progress is known, and in snapshots and thumbnails, so pictures match from run to run.
- **Motion:** it reads `\.forgeMotion`: the speed scales the print (four slow durations to print, one to hold); with motion reduced or a speed of 0 it's the system's still placeholder. VoiceOver reads "Loading".
- **Not for:** one thing loading on its own (a spinner in place), or progress with a value to show (`ProgressView(value:)`).
- **Used in:** the Gallery's cards, rows and Search results while their pictures draw, and a whole-screen entry's stage.

## Styles: extending iOS's own controls (rule 49)
When a control needs another look or behavior, write a style for iOS's own control rather than a new control. The control keeps its role, states, keyboard, pointer and accessibility; only its look changes. `CompactTipViewStyle` (TipKit's tip, restyled) is the model.
- **Name** a style `<What><Kind>Style` and give it a short form in an `extension <Kind>Style where Self == …`, the way Apple does: `ShutterButtonStyle` is `.buttonStyle(.shutter)`.
- **Public or private:** a style screens use is `public`, in `Packages/ForgeUI/Sources/ForgeUI/Kit/Styles/` (one file per kind) or in its pattern family's folder when only that family uses it, and has a Gallery entry. A style that's only how one component draws itself is `private` to that component.
- **One style per look:** variation goes in parameters, such as a fill or `ControlSize`, never in another type.
- **Shared values** the styles repeat (the tint wash, the scrim, ring and selection widths) are in `StyleMetrics`; spacing stays `Tokens.Spacing`.
- **Toggles:** a `ToggleStyle` drawn from a `Button` calls `toggleTraits(isOn:)`, so VoiceOver hears a toggle and its state the same way in every style.

| Style | Short form | For |
|---|---|---|
| `CapsuleLabelStyle` | `.labelStyle(.capsule(_:size:showsTitle:))` drawn in the environment's tint (`.labelStyle(.capsule(.accent)).tint(c)`; `.tinted(c)` is shorthand), `.overlayCapsule`, `.coaching(_:)`, `.captureBadge(_:)` | Badges, chips, marks, readings and instructions: quiet, tinted, accent, glass, dark glass or scrim, sized by `ControlSize` |
| `FeatureLabelStyle`, `SymbolCaptionLabelStyle` | `.labelStyle(.feature)`, `.labelStyle(.symbolCaption)` | A feature's tile beside its words (What's New, guides); a symbol over its caption (tool pickers, symbol grids) |
| `RingProgressViewStyle`, `RingGaugeStyle` | `.progressViewStyle(.ring)`, `.gaugeStyle(.ring)` | A value as a ring around its label: progress, a countdown, the shutter's series |
| `StepsProgressViewStyle` | `.progressViewStyle(.steps(_:))` | Where you are in a welcome or setup wizard |
| `MetricChipLabeledContentStyle`, `MetricLabeledContentStyle` | `.labeledContentStyle(.metricChip)`, `.labeledContentStyle(.metric)` | Live readings as chips (a `MetricChip` takes a real `Gauge`, tinted with `.tint(_:)`); the big figures a card leads with |
| `CardGroupBoxStyle`, `TappableCardButtonStyle` | `.groupBoxStyle(.card)`, `.cardRows`, `.inCard(padding:)`; `.buttonStyle(.card)` | Cards: one that shows something, one that opens something (below) |
| `GlassGroupBoxStyle` | `.groupBoxStyle(.glass)`, `.glass(_ glass: Glass)` taking Apple's `Glass` (`.glass(.regular.tint(c.opacity(0.45)))`); `GlassGroupBoxStyle.solid` only for the Gallery's comparison | A glass card over imagery, such as a print's status over its camera: rule 33's one exception; iOS's glass adapts to Reduce Transparency and Increase Contrast by itself |
| `CardRowLabeledContentStyle` | `.labeledContentStyle(.cardRow)` | The layout of a row inside a card (a `RowsCard`, or `CardRows` without the card); rows on a page that can be a `List` go in a `List` (rule 51) |
| `LinkRowButtonStyle` | `.buttonStyle(.linkRow)`, `.linkRow(.web)` (↗, opens Safari) | A row in a card that opens something: a `Button` or `NavigationLink` around a `LabeledContent`, with the pressed fill and the row end |
| `HoldToConfirmButtonStyle` | `.buttonStyle(.holdToConfirm(.ring))` | A `PrimitiveButtonStyle`: the action runs when the hold completes; the emergency stop |
| `ChipToggleStyle` | `.toggleStyle(.chip)`, `.chip(sliding:)` | Filter chips; one choice among several |
| `TileButtonStyle` | `.buttonStyle(.tile(selected:))` | Picture cards you choose by looking (rule 20) |
| `SwatchButtonStyle`, `GlyphButtonStyle` | `.buttonStyle(.swatch(_:selected:))`, `.buttonStyle(.glyph(fill:selected:))` | A curated grid of colors or symbols: personal touches, filaments |
| `GlassControlGroupStyle` | `.controlGroupStyle(.glass)` | Related actions in one glass capsule over a canvas |
| `GlassDisclosureGroupStyle` | `.disclosureGroupStyle(.glass)` | A glass chevron over a picture that opens a row of HUD toggles (Camera's top row) |
| `CompactTipViewStyle` | `.tipViewStyle(.compact)`, `.forgeTipStyle()` | Every tip, set once at the root |
| `ShutterButtonStyle`, `HoldShutterButtonStyle`, `LevelGaugeStyle`, `CoverageGaugeStyle` | `.shutter`, `.holdShutter(…)`, `.level(…)`, `.coverage(…)` | Capture only, so in `Patterns/Capture/` |
| `GlassToggleStyle` | `.toggleStyle(.glass)` | Toggles in a capture or media HUD: iOS's own `Toggle` (`.toggleStyle(.button)`) in a circular glass button, tinted glass and the symbol's fill while on, with a selection haptic |

## What gets wrapped (rule 13)
Liquid Glass (`glassEffect`, `GlassEffectContainer`, the `.glass` button styles), `ConcentricRectangle`, the close and confirm roles and `backgroundExtensionEffect` are the platform's core API: screens and the kit use them directly. Only a workaround or an `#available` branch sits behind a wrapper of ours, one per API, in `Packages/ForgeUI/Sources/ForgeUI/Kit/Adaptations.swift` (the tab bar's minimizing and accessory, Search in its own circle, `stickyBar`, the adaptive panel, zoom transitions and a toolbar item's zoom source). A wrapper says in its doc comment which iOS change it covers.

## Cards (rules 50 and 33)
A card is a look on one of Apple's two containers, never a container of ours ([`conventions/swiftui.md`](../conventions/swiftui.md#cards), Gallery entry `kit.card`):
- **Shows something:** a `GroupBox` with `.groupBoxStyle(.card)`: the label above the content, padded (`Tokens.Spacing.l`, `m` at the compact size), full width. `.cardRows` for rows that pad themselves; `.inCard(padding:)` wraps a view in one. The Rows, Summary and Action cards, `IdentityCard` and `StatTile` (a number with its history: `chart: .bars(…)` or `.sparkline(…)`, and a `MetricTrend`) are built this way.
- **Opens something:** a `NavigationLink` or `Button` with `.buttonStyle(.card)`. Its label is the card's content and pads itself (the Model, Editorial, Media and Printer kinds lay out their art with `ArtCardLayout`: inset, beside the words, or under them full bleed). It shrinks a little while pressed, lifts under a pointer, and gives a context menu's preview and a zoom transition the card's shape. `CardLink` is a navigation link with this style that a page zooms out of.
- **Options in the environment,** set once on the container that holds the cards, like `controlSize`: `.cardEdge(_:)` (`none`, the default; `border`, a hairline in the separator color; `shadow`; `borderAndShadow`) and `.cardSize(_:)` (`compact`, `regular`, `large`, `wide`, `fullBleed`).
- **The surface** is the page's `backgroundStyle` when it sets one (a plain page sets the plain surface, `Backdrop.plainSurface`), the grouped surface otherwise. Cards are solid; glass is for controls (rule 33). The one exception is a card over imagery that *is* the page, such as a print's camera: a `GroupBox` with `.groupBoxStyle(.glass(_:))`.
- **Rows without the card:** `CardRows(spacing:inset:) { … }` is the rows a `RowsCard` draws, with its dividers, `.cardRow` and row inset, and no card. Siri snippets, widgets and Live Activities use it, since the system draws their platter (rule 51).
- **In a `List`:** a card is plain content (`ImageCardRow`), in a section of its own, with `listCardRow()` giving the row the grouped surface and no insets, so the list draws its shape.
- **States through iOS's values:** loading is `.redacted(reason: .placeholder)`, which the card prints in (rule 47); disabled is `.disabled(true)`, which dims it; selection is the container's select mode (`selectionMark`); error and offline are overlays on the content (`cardState(_:)` sets all of these from one value).

## Spacing
iOS decides most spacing; we decide only what it has no default for ([forge-ios#233](https://github.com/h3ckman/forge-ios/issues/233)).
- **Lists and forms:** their own insets, section gaps, row heights and rounded sections. Never pad a `List` or `Form` or set its content margins. Hide its background (`.scrollContentBackground(.hidden)`) only where it sits on a backdrop of ours, like the Gallery's `.fill` stage, so its sections show on that backdrop.
- **Page margins:** a scrolling page of our own (cards, a stage, About) uses the system's default padding, `.padding(.horizontal)` and `.padding(.vertical)`, never a token: it's iOS's standard margin (16 pt on iPhone today), it lines our content up with a list's rows, and it follows iOS if that changes. A horizontal scroll view's `contentMargins`, which has no default, takes `Tokens.Spacing.l`, the same 16 pt.
- **Bars:** toolbars, tab bars, sheets and popovers keep the system's spacing. `stickyBar` puts `Tokens.Spacing.s` between the bar and the page's content (`safeAreaBar(spacing:)`), so a list's first section doesn't touch a horizontal menu (`spacing: nil` takes the system's own); screens add no padding of their own around a sticky bar.
- **Ours, from tokens:** between a page's blocks (a stage, its variants, its states, About) `Tokens.Spacing.l`; between Browse's sections `xxl`; between cards in a grid `m`; inside a card `l`; a caption under what it explains `s` (iOS has no default gap for a `VStack` of blocks or a card grid that matches these).

## Tokens in SwiftUI
`import ForgeUI` re-exports `ForgeTokens`.
- **Numbers:** `Tokens.Spacing.l`, `Tokens.Radius.l`, and `Tokens.Size.hitTarget` go straight into `padding`, `spacing`, and frames.
- **Colors:** colors are shape styles that follow light, dark, and increased contrast, as in `.foregroundStyle(Tokens.Color.Printer.heating)`. The app's color is the tint, never named: `.tint`, or the kit's `tintColor` where an API needs a `Color` ([TintShapeStyle](https://developer.apple.com/documentation/swiftui/tintshapestyle), rule 30). Tokens give product colors (printer and job states, heat, filament, G-code) and never copies of iOS's system colors, which stay dynamic (`.secondary`, the fills, the grouped backgrounds). `Tokens.Brand` (bronze, steel, the ember line, the temperature scale) is for later features; no screen uses it yet.
- **The person's appearance:** `.appAppearance(_:)` with an `AppAppearance` (`Kit/Appearance.swift`), applied once at the scene's root. It sets the person's accent and light or dark as environment values. It also sets the windows' tint, for what UIKit draws, and the scenes' light or dark. It changes values, never structure ([`conventions/ui.md`](../conventions/ui.md) rule 53).
- **Type and motion:** `Font.forge(Tokens.Typography.numeric)`; `Animation.forge()` is a spring (`.smooth(duration:)`), and `Animation.forge(duration:easing:)` keeps a token's curve where nothing interrupts it.
- **Layout:** `WorkspaceLayout` reads the breakpoints of our layout classes from `Tokens.Layout`. They decide density inside a column; Apple's size class (compact or regular) decides structure ([`conventions/ui.md`](../conventions/ui.md) rule 3).
- **Regenerating:** after a token change is committed in forge, run `swift run --package-path Packages/ForgeTokens forge-tokens`.

## Adoption so far, and follow-ups
These now use tokens:
- The Printer tab: spacing, card radius and surface, background, state colors, the warning color, and the emergency stop as `HoldToConfirmButton`.
- The preflight sheet's check colors.
- Project file rows.
- The error colors in the object list and the inspector.
- The Workspace's floating inspector: width, radius, padding.
- The slice result in the inspector, as `SliceSummary`.

The follow-ups below change a look or a snapshot rather than swap an equal value, so they were left for later:
- Show the Printer tab header as a `PrinterStateBadge`. Its words are richer than the seven states, so pass them as the label.
- Make temperature targets (`TemperatureSheet`) and the printer form's build volume `NumberEntry`s.
- Draw `CanvasPlaceholder` and the plate canvas background in `color.canvas.background`, and re-record the Workspace snapshots.
- Give the G-code preview its palette from `Tokens.GCode` once the app shows `GCodePreview`. Build `GCodePreview.Palette` from `Tokens.GCode.Feature.byName` (its keys are GCodeKit's `Feature` raw values), `travel`, `Gradient.all`, `Tool.all`, and `toolMarker`.
- Bring the off-scale spacings onto the scale (6 pt in the preflight sheet, slice progress, and the printer form), and the canvas controls' 50 pt offset.
- Add snapshot tests of the components themselves, beside the Workspace's.

## Tips, help and the welcome (forge D-49)
Native code beside the screens that use them ([forge-ios#223](https://github.com/h3ckman/forge-ios/issues/223)); the specs are forge `design/components/tips.md` and, for the welcome, `walkthrough-sheet.md`'s hero. Text is in the code, so Xcode's String Catalog picks it up like any other app string.

- **Tips:** one TipKit `Tip` struct per tip, in the file of the screen that shows it, with its id, text, symbol and rules, and no `MaxDisplayCount`: TipKit counts a display each time a `TipView` appears (scrolled back into view, the tab or panel reopened), so a count ends a tip the person hasn't read ([#229](https://github.com/h3ckman/forge-ios/issues/229)). A tip stays until it's closed, its button is used, or the person does what it says. Rules read TipKit parameters and events declared beside them (`WorkspaceGesturesTip.opened`, `TourPrinterTip.printerConfigured`), and every tip's rules also read `TipsSetting.$showsTips`. The screen shows it with `TipView(tip) { action in … }` and handles its buttons in that closure; a tip a button or the person's own action has used ends with `invalidate(reason: .actionPerformed)`. Ids never change: TipKit remembers by them. An inline tip sits in the screen's scrolling content, at the top or beside what it explains, so it scrolls like the rest (Apple's inline `TipView`), never pinned in a `safeAreaInset`; the Workspace's gestures tip is the one overlay, because the canvas under it doesn't scroll.
- **Settings › Help:** Show tips (`TipsSetting.isOn`, in `UserDefaults` and mirrored into the parameter), Reset tips (`TipsSetting.resetAll()`, each tip's `resetEligibility()`), Help pages, and the welcome. `TipsSetting.configure()` sets TipKit up once at launch; `.forgeTipStyle()` at the root draws every tip with `CompactTipViewStyle` (ForgeUI). A tip at the top of a stack with no spacing of its own gets the space under it outside its card, only while the `TipView` has a height (`onGeometryChange`; a hidden one has none), so a closed tip leaves no gap (Discover's and Search's sign-in card).
- **Help:** Markdown pages in `App/Resources/Help/` (a folder in the app's resources), one per `HelpTopic`; the first `# ` heading is the title, and `forge-help://topic` links open another page. `HelpView(page)` renders one, `HelpLibraryView()` lists them with search (Settings › Help), and Search lists and searches them. Any screen opens one with `@Environment(\.openHelp)`: `openHelp(.printers)` presents it in a sheet. `.helpSheet()` sets the action at the root and at the root of full-screen covers (the Workspace).

### The first user paths
- **First-launch welcome:** `WelcomeView`, one screen, once (`welcomeOnFirstLaunch`; plan [`plans/done/first-launch.md`](../plans/done/first-launch.md), [#196](https://github.com/h3ckman/forge-ios/issues/196)): the app's icon (`AppMark` in `App/Sources/Assets.xcassets`), "Welcome to Thingforge", three rows (Discover, Create, Slice and print), the privacy line with Learn more, and Continue. `welcomeSheet` presents it full screen at compact width and as a form sheet at regular width; only its button closes it, and closing sets `WelcomeView.hasBeenSeen`, which the tour's tips wait for. It asks nothing (forge D-49, 2026-12-13): AI is offered the first time Create would use it (`localModelPrompt`), the printer from the Printer tab's empty state, tips stay on until Settings › Help › Show tips; nothing about storage (D-12 rev 6) and no permission. Settings › Help reopens it, with Done for its button. Its rebuild uses ForgeUI's `WelcomeScreen` (`Patterns/Flows/`, Gallery entry `kit.welcome-screen`): `PrintedMark` as the hero, playing once, with `WhatsNewSheet`'s feature rows and note, Continue at the bottom, and an optional quieter choice under it.
- **Tour:** `TourStartTip` (Discover) after the welcome; `TourPrinterTip` once a printer is set up too.
- **Discover and Search:** `DiscoverSignInTip` while sites are offered and none is signed in (`docs/features/discover.md`).
- **Printer:** no tip when discovery finds nothing: Add a printer's own *No printers found* section explains zeroconf every time, with Moonraker's docs and the help page (#27); `PrinterHealthTip` in the health card the first time it finds something.
- **Create:** `PartGoalTip` or `ScanGoalTip` in the panel after the first change of goal.
- **Workspace:** `WorkspaceGesturesTip` over the plate, `FirstSliceTip` in the inspector after the first slice.

Next:
- The printer setup walkthrough (D-48), built as its own screens; help pages in Spotlight.
