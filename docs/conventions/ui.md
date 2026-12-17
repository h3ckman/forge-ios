---
paths:
  - "App/Sources/**"
  - "Gallery/Sources/**"
  - "Extensions/**"
  - "Packages/ForgeUI/Sources/**"
  - "Packages/LiveActivityShared/Sources/**"
  - "Packages/{ModelViewer,CaptureKit}/Sources/**"
  - "Packages/ForgeTokens/Sources/ForgeTokens/**"
---

# Thingforge on iOS: the rules

**Status:** Current ([#233](https://github.com/h3ckman/forge-ios/issues/233), [#260](https://github.com/h3ckman/forge-ios/issues/260)) · **Updated:** 2026-12-16 · **Part of:** forge D-63

The rules every Thingforge iOS screen follows. iOS is the base: SwiftUI's own controls, styles, colors, type and glass, as Apple ships them. These rules only add what Thingforge decides. Apple's [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/) are the reference for everything else, and a rule that rests on a HIG page links it; a rule with no Apple source behind it says it's our own. How the SwiftUI behind these rules is written, with Apple's references, is [`conventions/swiftui.md`](swiftui.md).

**How strictly to read them:** Apple's guidance is always weighed, and it's read for its intent. Where Apple is exact (how a control is built, what an API is documented to do, the accessibility minimums), these rules are exact too. Where Apple is loose, or its own apps do a thing more than one way, a rule gives a default and the variations Apple's apps allow, and a screen chooses within them. A richer view than Apple ships is welcome when it's built the way SwiftUI intends and looks and behaves like iOS. Rule 52 says how.

This page is the one copy. The Gallery app bundles it and shows it on its Rules tab, and every Gallery entry cites the rules it follows by number ([`gallery.md`](../ui/gallery.md)). Cite a rule as UI-n. Numbers never change: a retired rule keeps its number and says so, and a new rule takes the next number in the topic it belongs to. Each rule ends with the check that covers it; "Review" means a person looks, in the Gallery or the PR's snapshots.

## Structure

### 1. iOS is the base
Use SwiftUI's controls, styles, colors, text styles, materials and glass as they come. Never redraw or imitate a control iOS has: a design that needs a tab bar uses `TabView`, never a row of buttons that looks like one. A control that needs another look keeps iOS's control and changes through its style protocol (rule 49). A pattern is a recipe of native parts. Our own rule, resting on the whole HIG.
**Check:** Review; the no-literals lint (0d).

### 2. Kit first
A screen is built only from kit pieces: native controls and our components and patterns in ForgeUI. A piece a screen needs and the kit lacks goes into ForgeUI and the Gallery first, with sample data, its variants and states, the rules it follows and its snapshots. Kit pieces take plain values, never app models. Our own rule (forge D-63).
**Check:** The registry check: every ForgeUI component has a Gallery entry (0d).

### 3. iPhone and iPad together
Every screen has both layouts, laid out by its window, never by the device: iPad windows resize freely (forge D-25). Apple's size class, compact or regular, decides the structure: tab bar or sidebar, split-view columns, sheet or inspector ([HIG: Layout](https://developer.apple.com/design/human-interface-guidelines/layout#Size-classes)). Our four layout classes (compact, medium, expanded and large, plus compact height, from ForgeUI's `WorkspaceLayout`) decide density inside a column. They're our own, shared with Android and the web, and never called size classes.
**Check:** Snapshots at iPhone and iPad.

### 4. The shell
Thingforge's tabs sit in the floating tab bar: Discover, Create, Library, Printer, and Search. Settings opens from a toolbar button, never a tab. On iPad the tabs adapt to a sidebar (`.sidebarAdaptable`). Search takes its own circle (rule 11), the bar shrinks as a page scrolls (ForgeUI's `minimizesTabBarOnScroll()`), and live status moves inline beside it (rule 6): the Gallery's tab bar, Alex's pick at checkpoint 0a. ([HIG: Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars))
**Check:** Review.

### 5. Tabs only navigate
A tab never runs an action. Never hide or disable a tab because its content is missing: its page shows an empty state (rule 22). A tab's badge marks something that needs attention, such as a failed print, never a count of new things. ([HIG: Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars))
**Check:** Review.

### 6. Live status lives in the bar
Status that runs while you do other things, such as a print, sits in the tab bar's bottom accessory (`tabViewBottomAccessory`). It shows less when inline beside the minimized bar, and opens its live page. ([HIG: Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars))
**Check:** Review.

### 7. Detail pages and editors
Detail pages, such as a model or the live printer, float their controls over the content with no bar: our own rule. Editors, such as the plate, Measure and the generators, open as a full-screen cover that zooms from where they started and close with an X. The tab bar stays while people move between sections and hides only under a modal like this ([HIG: Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars)).
**Check:** Review.

### 8. Setup and settings are sheets
Setup flows and settings open as sheets with their own navigation, so the page behind keeps its place. Our own rule.
**Check:** Review.

### 9. Live status in the subtitle
A page's live state goes in the subtitle under its large title (`navigationSubtitle`), for example "Printing · 42%". Our own rule.
**Check:** Review.

### 10. Row ends
↗ for a row that leaves the app, › for a row that goes somewhere in it, and nothing for a read-only value. The › is the system's disclosure indicator ([HIG: Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)); the ↗ is our own rule.
**Check:** Review.

### 11. Search
Search is its own tab, in its own circle at the tab bar's trailing end (`Tab(role: .search)` on a searchable `TabView`, with ForgeUI's `searchTabInOwnCircle()`); tapping the circle focuses the field at once: the HIG's button appearance for search as a tab ([HIG: Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars), [Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields)). Before anything is typed, the page under the active field shows its landing content: recent searches and suggestions. Its field sits at the bottom for long lists, under the title on search-first pages, and above the keyboard while it's focused, with a close circle. Scopes, tokens and suggestions are the system's (`searchScopes`, `searchable(text:tokens:)`, `searchSuggestions`).
**Check:** Review.

### 12. Select mode
In select mode the title becomes the count, and the bottom actions wake when something is selected. Our own rule, modeled on Photos and Files.
**Check:** Review.

### 13. Built to last
Compose Apple's parts and copy none of Apple's sizes: no bar heights or insets in our tokens, and containers size themselves. Outer shapes take our radius tokens; anything inside a container is concentric (`ConcentricRectangle`). Liquid Glass and iOS 26's button roles are the platform's core API and are used directly; only workarounds and `#available` branches sit behind one small wrapper of ours, in ForgeUI's `Kit/Adaptations.swift`. Nothing reaches into UIKit's view hierarchy or uses private API. Hard deprecations fail the build in ForgeUI and the Gallery; most of Apple's are soft, which the compiler doesn't flag, so the spelling lint catches those ([`conventions/swiftui.md`](swiftui.md#spellings)). Our own rule.
**Check:** The build (hard deprecations are errors); the spelling lint, `SourceLintTests`; the yearly pass on each new iOS beta, from the Gallery's snapshots.

### 14. Apple's kit stays private
Apple's design resources license allows its UI kits only for mock-ups, and forbids copying and derivative works. Nothing from them goes into git: no renders, no component or color-variable names, no measured values. Our values come from the SDK, the public HIG, or our own design, and say which. Our own rule, from Apple's [design resources](https://developer.apple.com/design/resources/) license.
**Check:** Review.

### 49. Extend a native control before building one
When a control needs another look or behavior, keep iOS's own control and change it through its style protocol (`ButtonStyle`, `PrimitiveButtonStyle` for a custom interaction such as a hold, `ToggleStyle`, `LabelStyle`, `GaugeStyle`, `ProgressViewStyle`, `GroupBoxStyle`, `LabeledContentStyle`, `ControlGroupStyle`, `DisclosureGroupStyle`, `TipViewStyle`) or its modifiers, as `CompactTipViewStyle` restyles TipKit's tip: roles, states, keyboard, pointer and accessibility stay iOS's. Build from scratch only when neither can do it, and say why in its doc comment. Name a style `<What><Kind>Style` with a short form (`.buttonStyle(.shutter)`, `.toggleStyle(.chip)`). A style screens use is public, lives in ForgeUI `Kit/Styles/` (or its pattern family's folder when only that family uses it) and has a Gallery entry; a style that's how one component draws itself is private to it. One style per look: variation goes in parameters, not new types, and never a parameter for what the environment carries (the tint, `controlSize`, `isEnabled`). A style keeps `configuration.label` for VoiceOver. A toggle style drawn from a `Button` tells VoiceOver it's a toggle with `toggleTraits(isOn:)`. `PickerStyle`, `TextFieldStyle`, `ListStyle` and `TabViewStyle` have no public `makeBody`, so a control with a Picker's shape is a container of ours that takes content, as Apple's custom containers do ([Button](https://developer.apple.com/documentation/swiftui/button), [ToggleStyle](https://developer.apple.com/documentation/swiftui/togglestyle), [Creating custom container views](https://developer.apple.com/documentation/swiftui/creating-custom-container-views)).
**Check:** Review; `RegistryTests.everyPublicStyleHasAnEntry` in the Gallery's tests.

### 52. Follow Apple in spirit
Apple's guidance is the yardstick for every screen and is always weighed, but it's read for what it's trying to achieve, not line by line. Where Apple is exact, we're exact. Where it's loose, or its own apps do a thing more than one way, we choose within what Apple does and say which example we follow. A richer view than Apple's own is welcome when it's built the way SwiftUI intends and looks and behaves like iOS. Our own rule, after how Apple's current apps read the HIG.
- **Always exact.** How a thing is built: iOS's control with its style protocol (rule 49), `Button` roles, environment values, Apple's container API, `Layout`, value-based navigation, and Apple's own adaptations left to work (glass under Reduce Transparency, a popover becoming a sheet). What an API is documented to do: rely on its documentation, never on behavior Apple doesn't promise. The accessibility minimums (rules 41–45). No private API and no deprecated spellings (rule 13). And nothing a person already has is lost: a look, a feature or a state. A change that breaks one of these is wrong, however it looks.
- **Chosen within Apple's range.** The exact arrangement where Apple gives no single answer: which side a sheet's X sits on, or whether it needs one (rule 16); how much a card holds; how a page combines kit pieces; a custom look on a native control; how a page shows richer content than Apple's apps do. Choose what Apple's current apps do in the same situation, name that example in words ("Maps' Preferences sheet"), and keep one choice across a flow and across Thingforge.
- **Where to look, in order.** SwiftUI's documentation, for what an API does. The [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/), for intent. Apple's current apps, for practice: Alex keeps a private set of reference screenshots of them, which reviews may cite by app and screen but never copy into the repo (rule 14). Apple's sample code. Then our own taste. When the HIG's text and Apple's own apps disagree, the apps show what Apple does in that case, as with the sheet's X, which sits beside a large title on the trailing side.
- **Richer views, built the same way.** A view may go further than Apple's own when it's composed from native parts and kit pieces (rule 2); adapts to the window, the text size, both appearances, Reduce Motion, Reduce Transparency and Increase Contrast; works with the system's behavior rather than overriding it; has one way to build each look (rule 49); and stays legible and calm beside the system's own screens.
- **How a rule is written.** A rule gives its default, the variations Apple's apps allow, and its red lines, and says which parts are Apple's and which are ours. A review treats a break in an exact part as a fix, and a choice within Apple's range as a note that names its example.

**Check:** Review: a PR names the Apple source, or the app and screen it follows, for every choice where Apple is loose.

## Presentation

### 15. One sheet at a time
A sheet may push pages inside its own navigation, but never presents a second sheet over itself. Use detents where the page behind stays useful, and `presentationBackgroundInteraction` when you should keep touching it. ([HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets), [Modality](https://developer.apple.com/design/human-interface-guidelines/modality))
**Check:** Review; the interaction tests (0d).

### 16. The sheet's top bar
Where the close X goes follows the title style, as Apple's current apps do. A sheet with a large title: X trailing. A sheet with an inline title, and a task sheet: X leading, a centered title, and the check trailing. A page pushed inside a sheet: the back circle leading, X trailing. Where Apple's own apps vary, a variation is allowed, but one flow stays consistent. The X is a way out, not a requirement: a sheet that's part of its page, resting at a detent with a grabber (as Find My's and Maps' are), may leave it out, and every other sheet keeps a visible way to close as well as the swipe. When there is an X, it's `Button(role: .close)` in a `ToolbarItem` with its placement written out: `.topBarTrailing` for trailing, `.cancellationAction` for leading. Apple's guidance is loose here, so this rule is read in spirit (rule 52; [HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets), [ButtonRole.close](https://developer.apple.com/documentation/swiftui/buttonrole/close)).
**Check:** Review.

### 17. The check stays gray
An editor's check stays gray until its form is valid and changed, then fills with the tint. A task's Next, Begin, Print and Send fill as soon as its form is valid, changed or not: a task opens on defaults that may already be right. Our own rule; the HIG backs one prominent Done on the trailing side ([HIG: Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)), not the gray state.
**Check:** Review; the interaction tests (0d).

### 18. Back is a circle; the last step says Done
Back is an icon circle. The last step of a flow drops the X and shows Done. Our own rule.
**Check:** Review.

### 19. Menus grow from their trigger
Menus grow out of their button and shrink back into it without dimming the page. Context menus lift the item and dim the rest. Destructive items go last, in red. Unavailable items stay, dimmed. ([HIG: Context menus](https://developer.apple.com/design/human-interface-guidelines/context-menus), [Menus](https://developer.apple.com/design/human-interface-guidelines/menus))
**Check:** Review.

### 20. Pickers by kind
A few options: a menu in the row. Options that need explaining: a pushed list with a footer. Visual options: picture cards. Instant switches: segmented. Our own rule, partly from [HIG: Pickers](https://developer.apple.com/design/human-interface-guidelines/pickers).
**Check:** Review.

### 21. Confirm before you lose something
Discarding changes, deleting and stopping a print ask first, with a confirmation dialog anchored to the button that started it. Popovers on iPad become sheets on iPhone, and the system adapts them. ([HIG: Action sheets](https://developer.apple.com/design/human-interface-guidelines/action-sheets), [Popovers](https://developer.apple.com/design/human-interface-guidelines/popovers))
**Check:** Review; the interaction tests (0d).

## Content

### 22. Empty, loading and error
Every content view has all three. Empty states are centered on tab roots and top-aligned in sheets, use `ContentUnavailableView`, and offer the one action that fills them. Loading keeps the layout: placeholders (`redacted` by default, or our printing placeholder, rule 47) or a spinner in place, then the result in the same spot. Errors say what happened and offer Retry. ([HIG: Loading](https://developer.apple.com/design/human-interface-guidelines/loading), [ContentUnavailableView](https://developer.apple.com/documentation/swiftui/contentunavailableview))
**Check:** Snapshots of each state; in the Gallery, Tune's Sample data (Empty, Busy) and Offline switches.

### 23. Three button weights
Weight comes from the style, never the size ([HIG: Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)). The styles are Apple's; which weight an action takes is partly ours (rule 52).
- **The default, in content:** filled (`.borderedProminent`) for the one main action, one or two on a view at most; bordered (`.bordered`) for equal or secondary choices; borderless text for Not Now under a filled button.
- **An empty state's action** may be bordered, a tinted capsule as in Find My's People, or filled, as in Health's Records and Fitness's Sharing. Bordered is the default, as the kit's `ContentStateView` draws it; filled suits an empty state whose action is the page's main one. The empty states of one flow or tab keep one weight.
- **Never:** two filled actions competing on one view; weight from a size, a custom fill or a bigger font; glass buttons (`.glass`, `.glassProminent`) off the control layer (rule 33).
**Check:** Review.

### 24. Buttons stack at the bottom
A page's or sheet's main buttons stack full width at the bottom, primary above secondary, with the content fading under them. Side by side only in alerts and small cards. Our own rule; the fade is `safeAreaBar`'s scroll edge effect.
**Check:** Review.

### 25. Every toggle is explained
By a footer, or a line under its label. ([HIG: Toggles](https://developer.apple.com/design/human-interface-guidelines/toggles))
**Check:** Review.

### 26. A privacy note at every first launch and permission
Every first-launch and permission screen says what stays on the device and what doesn't (forge D-24). Our own rule, partly from [HIG: Privacy](https://developer.apple.com/design/human-interface-guidelines/privacy).
**Check:** Review.

### 27. Tips teach a control
A popover tip points at the control it teaches. An inline tip sits in the scrolling content, with only an X or one link row. Tips appear one at a time, in order, and stay until they're read. ([HIG: Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help))
**Check:** Review.

### 28. AI output is marked
AI output carries its mark and names its provider, has a Beta capsule where it applies, and offers Report a Concern (forge D-51). Our own rule, partly from [HIG: Generative AI](https://developer.apple.com/design/human-interface-guidelines/generative-ai).
**Check:** Review.

### 29. Words from the String Catalog
No user-facing text is typed into a view except through the String Catalog. Sample data in the Gallery is ours and made up: never Apple's assets and never a real person's details. Our own rule.
**Check:** Review.

### 46. A spotlight shows where; a tip teaches how
A spotlight (ForgeUI's `spotlight`) dims the screen and lights one region at a time, with a line beside it: use it to show where things are on a screen that's new or has just changed, at most once, as a short tour of up to about five stops, or one stop that fades for a feature that just arrived. A popover tip (rule 27) teaches one control in place and is the default. Never a spotlight for something the screen should say itself, never two in a row, and never while the person is in the middle of a task. It always offers Done or dismisses with a tap outside or Escape, and VoiceOver reads each stop. Our own rule.
**Check:** Review.

### 47. Loading: Apple's placeholder first, printing in as our own
While something loads, every item keeps its place and the content arrives where it was (rule 22).
- **Apple's default:** the item laid out with sample content under `.redacted(reason: .placeholder)`; a `ProgressView` in place for one thing loading on its own (a button's action, a single value, a field in a sheet); `ProgressView(value:)` for a load with a known amount; `ContentUnavailableView` when it comes back empty ([HIG: Loading](https://developer.apple.com/design/human-interface-guidelines/loading), [redacted(reason:)](https://developer.apple.com/documentation/swiftui/view/redacted(reason:))). Native entries (`native.*`) show only these.
- **Our own: printing in.** A collection, list, table or chart may print each item in, layer by layer, with ForgeUI's printing placeholder: `.printingPlaceholder(isLoading:)` on an item laid out with sample content, or `PrintingPlaceholder` for an image or tile with no shape yet. The content fades in where the print was. Other custom loading looks are allowed on the same terms.
- **A custom look says it's custom.** Its kit piece and its Gallery entry name it as ours in `builtFrom` and whenToUse, say how it's built (on which of Apple's mechanisms) and why (what it adds over Apple's default). It keeps what the default gives: the item's place and size, and the system's still placeholder with Reduce Motion (rule 39).
- **The Gallery shows both** side by side, with when to use each.
- **Never:** a blank page or a lone spinner where items will appear; a custom loading look without its how and why; motion under Reduce Motion.
**Check:** Snapshots of the loading state; review with Reduce Motion on; the Gallery's loading entry.

### 50. Cards
A card is a look on one of Apple's two containers, never a container of ours: our own rule, as Apple has no card container and its one card API is tvOS's `CardButtonStyle`. A card that only shows something is a `GroupBox` with ForgeUI's card style (`.groupBoxStyle(.card)`); a card that opens something is a `NavigationLink` or `Button` with its card button style (`.buttonStyle(.card)`), so it keeps the system's press, focus, pointer and accessibility. Both take their edge and size from the environment, set once on the container that holds them (our own rule, modeled on `controlSize`). A card is solid (rule 33). Inside a `List` row a card is plain content, and the row gives it its color (`.listRowBackground`). How it's written: [`conventions/swiftui-layout.md`](swiftui-layout.md#cards).
**Check:** Review; the `kit.card` entry's snapshots.

### 51. A list is a List
Rows of things are a `List`, or a `Form` in settings and editors: `Section`s with titles, rows of `Label` and `LabeledContent`, swipe actions for row actions and `ContentUnavailableView` when it's empty (rule 22). Never stacks of rows with dividers drawn by hand (our own rule): a `List` brings separators, selection, editing, the grouped background and VoiceOver's row navigation ([HIG: Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)). The one exception is a few rows inside a card: ForgeUI's `RowsCard`, its rows laid out with `.cardRow`, and a row that opens something a `Button` or `NavigationLink` with `.buttonStyle(.linkRow)`; a whole page of rows is still a `List`. In a Siri snippet, a widget or a Live Activity the rows go without the card: ForgeUI's `CardRows`, the same rows `RowsCard` puts in its card. The system draws those views' platter, so a card would double it, and a scrolling `List` doesn't suit a glanceable view of fixed size ([HIG: Snippets](https://developer.apple.com/design/human-interface-guidelines/snippets), [HIG: Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets)). The rows and the card are ours; the platter and the size limits are Apple's.
**Check:** Review.

## Color and glass

### 30. One accent
The tint goes on actions, selection, links and the confirm check, never on body text. System controls keep their system colors: with the app's own accent toggles stay green, and red is only for destructive actions. The tint is the app's AccentColor from its asset catalog, which leaves switches green. When a person chooses another accent, the app applies it with `.appAppearance(_:)` (rule 53) and switches take it too, as Apple documents: `.tint(_:)` is how SwiftUI tints a switch, in place of `SwitchToggleStyle(tint:)` ([tint(_:)](https://developer.apple.com/documentation/swiftui/view/tint(_:))). Keeping them green under a chosen accent would take a branch or a tint on each toggle, which rule 53 rules out. Kit code never sets a tint of its own. ([HIG: Color](https://developer.apple.com/design/human-interface-guidelines/color), [Toggles](https://developer.apple.com/design/human-interface-guidelines/toggles))
**Check:** The contrast check (0d); review.

### 31. Roles, not values
Colors come from the system colors SwiftUI names (`.primary`, `.secondary`, `.tint`, the grouped backgrounds), the app's AccentColor from its asset catalog (forge's `color.accent`), and product colors straight from ForgeTokens (printer and job states, chart series, `HeatScale`). There's no theme object: iOS does the theming. The Gallery's System and complexion comparisons stay in the Gallery. ([HIG: Color](https://developer.apple.com/design/human-interface-guidelines/color))
**Check:** The no-literals lint, `SourceLintTests.noLiterals` in the Gallery's tests.

### 32. Product colors stay apart
Printer states, the heat scale, filament and G-code colors are Thingforge's own, and never stand in for the accent. A thing's own color, such as a filament's, carries through its flow. ([HIG: Color](https://developer.apple.com/design/human-interface-guidelines/color))
**Check:** Review.

### 33. Glass only on the control layer
Bars, tab bars, toolbars, menus, sheets and floating controls are Liquid Glass, and iOS gives them glass on its own. Content, including cards, is solid; content over a picture uses a standard material with hierarchical text. Over media, glass sits on the controls, and clear glass goes only over rich media, with a dimming layer when it's bright. Words over a camera or a photo (a hint, coaching, a readout) sit on a dark scrim capsule by default, ForgeUI's `InstructionCapsule` or `OverlayCapsule`, which reads over any picture, as Camera's zoom stops sit in dark circles. Glass is the richer option for those words wherever it stays legible: over the Gallery's five backdrops, with Reduce Transparency and Increase Contrast on, and with hierarchical text. A surface keeps one of the two for all its words. Glass shapes that sit together share one `GlassEffectContainer`; never glass on glass, and glass is tinted with its own tint, never a fill inside it. The one glass card is a print's status over its own camera, where the picture is the page (ForgeUI's `.groupBoxStyle(.glass(_:))`, taking Apple's `Glass`). iOS's glass adapts to Reduce Transparency and Increase Contrast by itself ([HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials), [Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)).
**Check:** Review, over the Gallery's five backdrops; words on glass also with Reduce Transparency and Increase Contrast on.

### 34. Identity from type and art
Thingforge's character comes from type, art and our own colors, not from restyled chrome: our own rule. The ground is iOS's own background, true black in Dark and lifting in sheets and popovers ([HIG: Dark Mode](https://developer.apple.com/design/human-interface-guidelines/dark-mode)), and cards are solid.
**Check:** Review.

### 53. Appearance changes values, never structure
The accent, light or dark, and any other look a person chooses reach views as environment values set once at the root, with ForgeUI's `.appAppearance(_:)`: an optional `.tint` and an optional `.preferredColorScheme` (nil is the app's AccentColor and the device's setting), plus the window's tint and style for what UIKit draws. Only the root passes a nil tint, where it leaves the app's AccentColor. Below it, a nil tint doesn't mean "the tint around me": it clears every `.tint` above it, so the view draws as if none were set, with text and links in the window's tint and switches, spinners and bordered fills in their system colors. So below the root, leave `.tint(_:)` off and apply it only to the view whose tint changes. Adding a tint isn't neutral either: any `.tint`, including `@Environment(\.tintColor)` and the color already in use, turns switches and a bordered button's fill to it, where the window's tint alone leaves them in their system colors. Switching keeps every stack, scroll position and state. The mechanism is Apple's ([tint(_:)](https://developer.apple.com/documentation/swiftui/view/tint(_:)), [preferredColorScheme(_:)](https://developer.apple.com/documentation/swiftui/view/preferredcolorscheme(_:))); offering the choice is ours.
- **Views draw with semantic styles:** `.tint`, `.primary` and `.secondary`, the backgrounds, materials, and ForgeTokens' product colors. A view that needs the accent as a `Color` (a chart series, a gradient, a UIKit bridge) reads `@Environment(\.tintColor)`, which always holds a concrete color; never a literal color. `Color.accentColor` is the window's tint, not the `.tint` around it ([accentColor](https://developer.apple.com/documentation/swiftui/color/accentcolor)), so inside a part that sets only `.tint` it still draws the window's accent; use the `.tint` style there. The `.tint` style never goes into `.tint(_:)`: the tint would refer to itself (rule 30).
- **Whoever makes the change animates it** (`withAnimation`), so SwiftUI's colors crossfade; views add no animation for it. What UIKit draws may switch at once.
- **Product colors don't follow the accent** (rule 32).
- **Never:** an `if`, `switch` or `?:` between views on an appearance value, or `AnyView` around content to apply one. A branch gives the content a new identity, so switching would reset it.
**Check:** Review; `SourceLintTests` flags a modifier that branches on a tint or color scheme around its content; the Ship gate's theme switch.

### 48. Capture surfaces are dark
A camera screen's control layer is always dark (ForgeUI's `captureSurface()`), whatever the app's appearance, as Camera and Measure are. The feed is evidence and stays neutral: never tinted, filtered or themed. The accent marks only what's selected or locked (the chosen mode, a toggle that's on, a locked focus or frame, a selected reading); everything else over the feed is white with a dark halo, or on glass. Data colors stay apart (rule 32): depth uses the heat scale and warnings the status colors, and a rough reading is dashed and says ± (rule 42). The shutter and capture targets keep their size at every density, and a printer's personal color never reaches capture. Our own rule, after Camera and Measure.
**Check:** Review over a camera feed; the capture entries' snapshots in Light, where they stay dark.

## Type and symbols

### 35. Text styles only
Text uses the system text styles (`.body`, `.headline`, …), so it scales with Dynamic Type. No fixed point sizes; numbers that change in place use tabular digits. ([HIG: Typography](https://developer.apple.com/design/human-interface-guidelines/typography))
**Check:** The no-literals lint, `SourceLintTests.noLiterals` in the Gallery's tests; snapshots at `accessibility3`.

### 36. Full color for what a thing is, flat for what you do
SF Symbols by name. Full-color icon tiles and multicolor symbols mark things with an identity: printers, connectors, materials, sources, settings sections. Flat symbols in one color are for actions and generic objects: share, add, more, sort, edit, close. A screen can use both. ([HIG: SF Symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols))
**Check:** Review.

### 37. Our symbols are ours
Custom symbols are drawn from scratch in Apple's custom-symbol template format, never modified from Apple's, and live in forge `design/icons/`. The HIG suggests starting from a similar symbol's exported template; ours start from scratch so they can ship on Android and the web too (forge D-23), which makes this our own rule ([HIG: SF Symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols)). Our templates are v5.0 with no Draw annotations, so `.drawOn` and the draw variable mode work only on Apple's symbols.
**Check:** Review.

## Motion

### 38. Native motion first
Use iOS's own motion: glass morphing, things growing from their source (`matchedTransitionSource` with a zoom transition), detents, bars minimizing, symbol effects, springs. Custom motion only where it explains a change. Effects tied to scrolling stay subtle (`scrollTransition`, `visualEffect`), explain where something is, and stop with Reduce Motion ([HIG: Motion](https://developer.apple.com/design/human-interface-guidelines/motion)).
**Check:** Review, with Replay and Slow in the Gallery.

### 39. Every motion has a Reduce Motion version
Where something would move, scale or turn, it lands at once or fades instead; decorative loops stop. This is exact (rule 52): a break is a fix. Information keeps updating, and nothing essential is shown only through motion ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility), [Motion](https://developer.apple.com/design/human-interface-guidelines/motion)).
**Check:** Review with Reduce Motion on; the Gallery's Motion switch.

### 40. Timing through the kit's policy
Motion is mostly a look, so most of it is chosen within Apple's range (rule 52). Our own rule, except Reduce Motion, which is Apple's (rule 39).
- **The default:** kit pieces and patterns animate through ForgeUI's motion policy (`.paced(_:value:moves:)`, `motion.resolve`, `resolveMovement`, `transition`), with durations and curves from forge's motion tokens (quick, standard, slow), so the Gallery's Speed switch and Reduce Motion reach them.
- **Allowed:** entries and scenes may animate directly, with `withAnimation`, `.animation(_:value:)` and a curve, duration or spring of their own, as long as they still honor Reduce Motion. Whether an animation goes through the policy, follows the Speed switch or uses the exact token is a note in review, never a fix.
- **Never:** motion that ignores Reduce Motion (rule 39); an animation or a feature lost; a glitch, a jump or a flash.
**Check:** Review with Reduce Motion on, and with Replay and Slow in the Gallery.

## Accessibility

### 41. Contrast
Text is at least 4.5:1 on its ground in Light and Dark, and 3:1 at 18 points and up and for bold text. Symbols and control borders are at least 3:1. ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility))
**Check:** The contrast check (0d); the accessibility audit (0d).

### 42. Color is never the only cue
A state shown in color also shows in a symbol, a shape or words. ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility))
**Check:** Review, with the Gallery's Color vision switch (Grayscale) and the device's Color Filters ([`gallery.md`](../ui/gallery.md#tune)).

### 43. Labels and targets
Every control has a VoiceOver label and a target of at least 44 points. ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility))
**Check:** The accessibility audit (0d).

### 44. Layouts reflow at the largest sizes
At the accessibility text sizes, rows stack and nothing clips or truncates what matters. ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility))
**Check:** Snapshots at `accessibility3`; the accessibility audit (0d); in the Gallery, the largest text sizes with Busy sample data and the Long language.

### 45. Reduce Transparency and Increase Contrast
Everything stays legible with either on. The system draws both for its own controls; our patterns follow the environment. ([HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility))
**Check:** Snapshots with Increased Contrast; review on a device with Reduce Transparency.
