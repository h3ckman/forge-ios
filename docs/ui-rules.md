# Thingforge on iOS: the rules

**Status:** Current (Phase 0a, [forge-ios#233](https://github.com/h3ckman/forge-ios/issues/233); cards and lists in Phase 0c, [#245](https://github.com/h3ckman/forge-ios/issues/245)) · **Updated:** 2026-12-15 · **Part of:** forge D-63 and forge `docs/plans/polish/00-phase-0.md`

The rules every Thingforge iOS screen follows. iOS is the base: SwiftUI's own controls, styles, colors, type and glass, as Apple ships them. These rules only add what Thingforge decides. Apple's [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/) are the reference for everything else, and a rule that rests on a HIG page links it. How the SwiftUI behind these rules is written, with Apple's references, is [`swiftui-conventions.md`](swiftui-conventions.md).

This page is the one copy. The Gallery app bundles it and shows it on its Rules tab, and every Gallery entry cites the rules it follows by number ([`gallery.md`](gallery.md)). Numbers never change: a retired rule keeps its number and says so, and a new rule takes the next number in the topic it belongs to. Each rule ends with the check that covers it; "Review" means a person looks, in the Gallery or the PR's snapshots.

## Structure

### 1. iOS is the base
Use SwiftUI's controls, styles, colors, text styles, materials and glass as they come. Never redraw, restyle or imitate a control iOS has: a design that needs a tab bar uses `TabView`, never a row of buttons that looks like one. A pattern is a recipe of native parts.
**Check:** Review; the no-literals lint (0d).

### 2. Kit first
A screen is built only from kit pieces: native controls and our components and patterns in ForgeUI. A piece a screen needs and the kit lacks goes into ForgeUI and the Gallery first, with sample data, its variants and states, the rules it follows and its snapshots. Kit pieces take plain values, never app models.
**Check:** The registry check: every ForgeUI component has a Gallery entry (0d).

### 3. iPhone and iPad together
Every screen has both layouts. Lay out by window size class (compact, medium, expanded, large, and compact height), never by device: iPad windows resize freely (forge D-25).
**Check:** Snapshots at iPhone and iPad.

### 4. The shell
Thingforge's tabs sit in the floating tab bar: Discover, Create, Library, Printer, and Search. Settings opens from a toolbar button, never a tab. On iPad the tabs adapt to a sidebar (`.sidebarAdaptable`). Search takes its own circle (rule 11), the bar shrinks as a page scrolls (ForgeUI's `minimizesTabBarOnScroll()`), and live status moves inline beside it (rule 6): the Gallery's tab bar, Alex's pick at checkpoint 0a.
**Check:** Review.

### 5. Tabs only navigate
A tab never runs an action. Never hide or disable a tab because its content is missing: its page shows an empty state (rule 22). A tab's badge marks something that needs attention, such as a failed print, never a count of new things.
**Check:** Review.

### 6. Live status lives in the bar
Status that runs while you do other things, such as a print, sits in the tab bar's bottom accessory (`tabViewBottomAccessory`). It shows less when inline beside the minimized bar, and opens its live page.
**Check:** Review.

### 7. Detail pages and editors
Detail pages, such as a model or the live printer, float their controls over the content with no bar. Editors, such as the plate, Measure and the generators, take over the bottom from the tab bar while they're open.
**Check:** Review.

### 8. Setup and settings are sheets
Setup flows and settings open as sheets with their own navigation, so the page behind keeps its place.
**Check:** Review.

### 9. Live status in the subtitle
A page's live state goes in the subtitle under its large title (`navigationSubtitle`), for example "Printing · 42%".
**Check:** Review.

### 10. Row ends
↗ for a row that leaves the app, › for a row that goes somewhere in it, and nothing for a read-only value.
**Check:** Review.

### 11. Search
Search is its own tab, in its own circle at the tab bar's trailing end (`Tab(role: .search)` on a searchable `TabView`, with ForgeUI's `searchTabInOwnCircle()`); tapping the circle opens the field ([HIG: Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars), [Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields)). Its field sits at the bottom for long lists, under the title on search-first pages, and above the keyboard while it's focused, with a close circle. Scopes, tokens and suggestions are the system's (`searchScopes`, `searchable(text:tokens:)`, `searchSuggestions`).
**Check:** Review.

### 12. Select mode
In select mode the title becomes the count, and the bottom actions wake when something is selected.
**Check:** Review.

### 13. Built to last
Compose Apple's parts and copy none of Apple's sizes: no bar heights, insets or radii in our tokens; containers size themselves and shapes are concentric (`ConcentricRectangle`). An API likely to change sits behind one small wrapper of ours, with any `#available` branch inside it. Nothing reaches into UIKit's view hierarchy or uses private API. Deprecations fail the build in ForgeUI and the Gallery.
**Check:** The build (deprecations are errors); the yearly pass on each new iOS beta, from the Gallery's snapshots.

### 14. Apple's kit stays private
Apple's design resources license allows its UI kits only for mock-ups, and forbids copying and derivative works. Nothing from them goes into git: no renders, no component or color-variable names, no measured values. Our values come from the SDK, the public HIG, or our own design, and say which.
**Check:** Review.

### 49. Extend a native control before building one
When a control needs another look or behavior, keep iOS's own control and change it through its style protocol (`ButtonStyle`, `ToggleStyle`, `LabelStyle`, `GaugeStyle`, `ProgressViewStyle`, `GroupBoxStyle`, `LabeledContentStyle`, `ControlGroupStyle`, `DisclosureGroupStyle`, `TipViewStyle`) or its modifiers, as `CompactTipViewStyle` restyles TipKit's tip: roles, states, keyboard, pointer and accessibility stay iOS's. Build from scratch only when neither can do it, and say why in its doc comment. Name a style `<What><Kind>Style` with a short form (`.buttonStyle(.shutter)`, `.toggleStyle(.chip)`). A style screens use is public, lives in ForgeUI `Kit/Styles/` (or its pattern family's folder when only that family uses it) and has a Gallery entry; a style that's how one component draws itself is private to it. One style per look: variation goes in parameters, not new types. A toggle style drawn from a `Button` tells VoiceOver it's a toggle with `toggleTraits(isOn:)`.
**Check:** Review; `RegistryTests.everyPublicStyleHasAnEntry` in the Gallery's tests.

## Presentation

### 15. One sheet at a time
A sheet may push pages inside its own navigation, but never presents a second sheet over itself. Use detents where the page behind stays useful, and `presentationBackgroundInteraction` when you should keep touching it.
**Check:** Review; the interaction tests (0d).

### 16. The sheet's top bar
A task sheet has Close (X) leading, a centered title, and the check trailing. A browse sheet has a large title and closes with `Button(role: .close)`, which iOS places. A pushed page has a back circle ([HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)).
**Check:** Review.

### 17. The check stays gray
A sheet's check, and Next, Begin and Send, stay gray until the form is valid and changed, then fill with the tint.
**Check:** Review; the interaction tests (0d).

### 18. Back is a circle; the last step says Done
Back is an icon circle. The last step of a flow drops the X and shows Done.
**Check:** Review.

### 19. Menus grow from their trigger
Menus grow out of their button and shrink back into it without dimming the page. Context menus lift the item and dim the rest. Destructive items go last, in red. Unavailable items stay, dimmed.
**Check:** Review.

### 20. Pickers by kind
A few options: a menu in the row. Options that need explaining: a pushed list with a footer. Visual options: picture cards. Instant switches: segmented.
**Check:** Review.

### 21. Confirm before you lose something
Discarding changes, deleting and stopping a print ask first, with a confirmation dialog anchored to the button that started it. Popovers on iPad become sheets on iPhone, and the system adapts them.
**Check:** Review; the interaction tests (0d).

## Content

### 22. Empty, loading and error
Every content view has all three. Empty states are centered on tab roots and top-aligned in sheets, use `ContentUnavailableView`, and offer the one action that fills them. Loading keeps the layout: placeholders (`redacted`; in a collection or table, the printing placeholder, rule 47) or a spinner in place, then the result in the same spot. Errors say what happened and offer Retry.
**Check:** Snapshots of each state; in the Gallery, Tune's Sample data (Empty, Busy) and Offline switches.

### 23. Three button weights
Filled for the one main action. Tinted for an empty state's action. Gray glass for equal or secondary choices, and text for Not Now under a filled button.
**Check:** Review.

### 24. Buttons stack at the bottom
A page's or sheet's main buttons stack full width at the bottom, primary above secondary, with the content fading under them. Side by side only in alerts and small cards.
**Check:** Review.

### 25. Every toggle is explained
By a footer, or a line under its label.
**Check:** Review.

### 26. A privacy note at every first launch and permission
Every first-launch and permission screen says what stays on the device and what doesn't (forge D-24).
**Check:** Review.

### 27. Tips teach a control
A popover tip points at the control it teaches. An inline tip sits in the scrolling content, with only an X or one link row. Tips appear one at a time, in order, and stay until they're read.
**Check:** Review.

### 28. AI output is marked
AI output carries its mark and names its provider, has a Beta capsule where it applies, and offers Report a Concern (forge D-51).
**Check:** Review.

### 29. Words from the String Catalog
No user-facing text is typed into a view except through the String Catalog. Sample data in the Gallery is ours and made up: never Apple's assets and never a real person's details.
**Check:** Review.

### 46. A spotlight shows where; a tip teaches how
A spotlight (ForgeUI's `spotlight`) dims the screen and lights one region at a time, with a line beside it: use it to show where things are on a screen that's new or has just changed, at most once, as a short tour of up to about five stops, or one stop that fades for a feature that just arrived. A popover tip (rule 27) teaches one control in place and is the default. Never a spotlight for something the screen should say itself, never two in a row, and never while the person is in the middle of a task. It always offers Done or dismisses with a tap outside or Escape, and VoiceOver reads each stop.
**Check:** Review.

### 47. Collections load by printing in
While a collection, list, table or chart loads its items, each keeps its place and prints itself in, layer by layer, with ForgeUI's printing placeholder: `.printingPlaceholder(isLoading:)` on an item laid out with sample content, or `PrintingPlaceholder` for an image or tile with no shape yet. The content fades in where the print was. A spinner in place is for one thing loading on its own (a button's action, a single value, a field in a sheet); a load with a known amount uses `ProgressView(value:)`. With Reduce Motion it's the system's still placeholder (rule 39).
**Check:** Snapshots of the loading state; review with Reduce Motion on.

### 50. Cards
A card is a look on one of Apple's two containers, never a container of ours. A card that only shows something is a `GroupBox` with ForgeUI's card style (`.groupBoxStyle(.card)`); a card that opens something is a `NavigationLink` or `Button` with its card button style (`.buttonStyle(.card)`), so it keeps the system's press, focus, pointer and accessibility. Both take their edge and size from the environment, set once on the container that holds them. A card is solid (rule 33). Inside a `List` row a card is plain content, and the row gives it its color (`.listRowBackground`). How it's written: [`swiftui-conventions.md`](swiftui-conventions.md#cards).
**Check:** Review; the `kit.card` entry's snapshots.

### 51. A list is a List
Rows of things are a `List`, or a `Form` in settings and editors: `Section`s with titles, rows of `Label` and `LabeledContent`, swipe actions for row actions and `ContentUnavailableView` when it's empty (rule 22). Never stacks of rows with dividers drawn by hand: a `List` brings separators, selection, editing, the grouped background and VoiceOver's row navigation ([HIG: Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)). The one exception is a few rows inside a card: ForgeUI's `RowsCard`, its rows in `.cardRow` or `.cardLinkRow`; a whole page of rows is still a `List`.
**Check:** Review.

## Color and glass

### 30. One accent
The tint goes on actions, selection, links and the confirm check, never on body text. System controls keep their system colors: toggles stay green, and red is only for destructive actions. The tint is the app's AccentColor from its asset catalog, which leaves switches green; kit code never sets a tint.
**Check:** The contrast check (0d); review.

### 31. Roles, not values
Colors come from the system colors SwiftUI names (`.primary`, `.secondary`, `.tint`, the grouped backgrounds), the app's AccentColor from its asset catalog (forge's `color.accent`), and product colors straight from ForgeTokens (printer and job states, chart series, `HeatScale`). There's no theme object: iOS does the theming. The Gallery's System and complexion comparisons stay in the Gallery.
**Check:** The no-literals lint, `SourceLintTests.noLiterals` in the Gallery's tests.

### 32. Product colors stay apart
Printer states, the heat scale, filament and G-code colors are Thingforge's own, and never stand in for the accent. A thing's own color, such as a filament's, carries through its flow.
**Check:** Review.

### 33. Glass only on the control layer
Bars, tab bars, toolbars, menus, sheets and floating controls are Liquid Glass, and iOS gives them glass on its own. Content, including cards, is solid. Over media, glass sits on the controls, never on the content ([HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials)).
**Check:** Review, over the Gallery's five backdrops.

### 34. Identity from type and art
Thingforge's character comes from type, art and our own colors, not from restyled chrome. The ground is true black in Dark, and cards are solid.
**Check:** Review.

### 48. Capture surfaces are dark
A camera screen's control layer is always dark (ForgeUI's `captureSurface()`), whatever the app's appearance, as Camera and Measure are. The feed is evidence and stays neutral: never tinted, filtered or themed. The accent marks only what's selected or locked (the chosen mode, a toggle that's on, a locked focus or frame, a selected reading); everything else over the feed is white with a dark halo, or on glass. Data colors stay apart (rule 32): depth uses the heat scale and warnings the status colors, and a rough reading is dashed and says ± (rule 42). The shutter and capture targets keep their size at every density, and a printer's personal color never reaches capture.
**Check:** Review over a camera feed; the capture entries' snapshots in Light, where they stay dark.

## Type and symbols

### 35. Text styles only
Text uses the system text styles (`.body`, `.headline`, …), so it scales with Dynamic Type. No fixed point sizes; numbers that change in place use tabular digits.
**Check:** The no-literals lint, `SourceLintTests.noLiterals` in the Gallery's tests; snapshots at `accessibility3`.

### 36. Full color for what a thing is, flat for what you do
SF Symbols by name. Full-color icon tiles and multicolor symbols mark things with an identity: printers, connectors, materials, sources, settings sections. Flat symbols in one color are for actions and generic objects: share, add, more, sort, edit, close. A screen can use both.
**Check:** Review.

### 37. Our symbols are ours
Custom symbols are drawn from scratch in Apple's custom-symbol template format, never modified from Apple's, and live in forge `design/icons/`.
**Check:** Review.

## Motion

### 38. Native motion first
Use iOS's own motion: glass morphing, things growing from their source (`matchedTransitionSource` with a zoom transition), detents, bars minimizing, symbol effects, springs. Custom motion only where it explains a change, and never tied to scrolling beyond the system's own.
**Check:** Review, with Replay and Slow in the Gallery.

### 39. Every motion has a Reduce Motion version
A fade, or nothing. Nothing essential is shown only through motion.
**Check:** Review with Reduce Motion on; the Gallery's Motion switch.

### 40. Timing from tokens
Durations and curves come from forge's motion tokens (quick, standard, slow), mapped to SwiftUI animations by ForgeUI.
**Check:** The no-literals lint (0d).

## Accessibility

### 41. Contrast
Text is at least 4.5:1 on its ground in Light and Dark, and 3:1 at 24 points and up. Symbols and control borders are at least 3:1.
**Check:** The contrast check (0d); the accessibility audit (0d).

### 42. Color is never the only cue
A state shown in color also shows in a symbol, a shape or words.
**Check:** Review, with the Gallery's Color vision switch (Grayscale and the three dichromacies).

### 43. Labels and targets
Every control has a VoiceOver label and a target of at least 44 points.
**Check:** The accessibility audit (0d).

### 44. Layouts reflow at the largest sizes
At the accessibility text sizes, rows stack and nothing clips or truncates what matters.
**Check:** Snapshots at `accessibility3`; the accessibility audit (0d); in the Gallery, the largest text sizes with Busy sample data and the Long language.

### 45. Reduce Transparency and Increase Contrast
Everything stays legible with either on. The system draws both for its own controls; our patterns follow the environment.
**Check:** Snapshots with Increased Contrast; review on a device with Reduce Transparency.
