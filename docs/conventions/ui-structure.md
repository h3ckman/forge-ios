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

# Thingforge on iOS: structure

**Status:** Current ([#233](https://github.com/h3ckman/forge-ios/issues/233), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310)) · **Updated:** 2026-12-17 · **Part of:** forge D-63

Structure: what iOS gives, the kit, the shell, and how to read Apple: part of the UI rules, [`ui.md`](ui.md). Read its introduction first; cite these as UI-n.

## Structure

### 1. iOS is the base
Use SwiftUI's controls, styles, colors, text styles, materials and glass as they come. Never redraw or imitate a control iOS has: a design that needs a tab bar uses `TabView`, never a row of buttons that looks like one. A control that needs another look keeps iOS's control and changes through its style protocol (rule 49). A pattern is a recipe of native parts. Our own rule, resting on the whole HIG.
**Check:** Review; the no-literals lint, `SourceLintTests.noLiterals`.

### 2. Kit first
A screen is built only from kit pieces: native controls and our components and patterns in ForgeUI. A piece a screen needs and the kit lacks goes into ForgeUI and the Gallery first, with sample data, its variants and states, the rules it follows and its snapshots. Kit pieces take plain values, never app models. Our own rule (forge D-63).
**Check:** Review; `RegistryTests.everyPublicStyleHasAnEntry` for styles; a registry check for every other ForgeUI component, once it exists (planned).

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
Search is its own tab, in its own circle at the tab bar's trailing end (`Tab(role: .search)`, with ForgeUI's `searchTabInOwnCircle()`); its field sits on the `TabView` at compact width and in the Search page's drawer at regular width, never both ([SWIFTUI-49](swiftui-navigation.md#49-one-global-search-field-in-one-place-by-size-class)); tapping the circle focuses the field at once: the HIG's button appearance for search as a tab ([HIG: Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars), [Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields)). Before anything is typed, the page under the active field shows its landing content: recent searches and suggestions. Its field sits at the bottom for long lists, under the title on search-first pages, and above the keyboard while it's focused, with a close circle. Scopes, tokens and suggestions are the system's (`searchScopes`, `searchable(text:tokens:)`, `searchSuggestions`).
**Check:** Review.

### 12. Select mode
In select mode the title becomes the count, and the bottom actions wake when something is selected. Our own rule, modeled on Photos and Files.
**Check:** Review.

### 13. Built to last
Compose Apple's parts and copy none of Apple's sizes: no bar heights or insets in our tokens, and containers size themselves. Outer shapes take our radius tokens; anything inside a container is concentric (`ConcentricRectangle`). Liquid Glass and iOS 26's button roles are the platform's core API and are used directly; only workarounds and `#available` branches sit behind one small wrapper of ours, in ForgeUI's `Kit/Adaptations.swift`. Nothing reaches into UIKit's view hierarchy or uses private API. Hard deprecations fail the build in ForgeUI and the Gallery; most of Apple's are soft, which the compiler doesn't flag, so the spelling lint catches those ([SWIFTUI-17](swiftui.md#17-never-a-spelling-from-the-left-column)). Our own rule.
**Check:** The build (hard deprecations are errors); the spelling lint, `SourceLintTests.noOldSpellings`, and the private-API lint, `SourceLintTests.noPrivateAPI` (`._name` after anything but `self`; `_UI…`, `_NS…` and `_SwiftUI…` names; `_printChanges()`; `NSClassFromString`, `NSSelectorFromString`, `.value(forKey: "…")`), in ForgeUI and the Gallery, and the repo check's `rules` check (`scripts/check.repo.sh`) in `App/`, `Extensions/` and the other UI packages; the yearly pass on each new iOS beta, from the Gallery's snapshots.

### 14. Apple's kit stays private
Apple's design resources license allows its UI kits only for mock-ups, and forbids copying and derivative works. Nothing from them goes into git: no renders, no component or color-variable names, no measured values. Our values come from the SDK, the public HIG, or our own design, and say which. Our own rule, from Apple's [design resources](https://developer.apple.com/design/resources/) license.
**Check:** Review.

### 49. Extend a native control before building one
When a control needs another look or behavior, keep iOS's own control and change it through its style protocol (`ButtonStyle`, `PrimitiveButtonStyle` for a custom interaction such as a hold, `ToggleStyle`, `LabelStyle`, `GaugeStyle`, `ProgressViewStyle`, `GroupBoxStyle`, `LabeledContentStyle`, `ControlGroupStyle`, `DisclosureGroupStyle`, `TipViewStyle`) or its modifiers, as `CompactTipViewStyle` restyles TipKit's tip: roles, states, keyboard, pointer and accessibility stay iOS's. Build from scratch only when neither can do it, and say why in its doc comment. Name a style `<What><Kind>Style` with a short form (`.buttonStyle(.shutter)`, `.toggleStyle(.chip)`). A style screens use is public, lives in ForgeUI `Kit/Styles/` (or its pattern family's folder when only that family uses it) and has a Gallery entry; a style that's how one component draws itself is private to it. One style per look: variation goes in parameters, not new types, and never a parameter for what the environment carries (the tint, `controlSize`, `isEnabled`). A style keeps `configuration.label` for VoiceOver. A toggle style drawn from a `Button` tells VoiceOver it's a toggle with ForgeUI's `toggleTraits(isOn:)` (the `.isToggle` trait and an On or Off value). `PickerStyle`, `TextFieldStyle`, `ListStyle` and `TabViewStyle` have no public `makeBody`, so a control with a Picker's shape is a container of ours that takes content, as Apple's custom containers do ([Button](https://developer.apple.com/documentation/swiftui/button), [ToggleStyle](https://developer.apple.com/documentation/swiftui/togglestyle), [Creating custom container views](https://developer.apple.com/documentation/swiftui/creating-custom-container-views)).
**Check:** Review; `RegistryTests.everyPublicStyleHasAnEntry` in the Gallery's tests.

### 52. Follow Apple in spirit
Apple's guidance is the yardstick for every screen and is always weighed, but it's read for what it's trying to achieve, not line by line. Where Apple is exact, we're exact. Where it's loose, or its own apps do a thing more than one way, we choose within what Apple does and say which example we follow. A richer view than Apple's own is welcome when it's built the way SwiftUI intends and looks and behaves like iOS. Our own rule, after how Apple's current apps read the HIG.
- **Always exact.** How a thing is built: iOS's control with its style protocol (rule 49), `Button` roles, environment values, Apple's container API, `Layout`, value-based navigation, and Apple's own adaptations left to work (glass under Reduce Transparency, a popover becoming a sheet). What an API is documented to do: rely on its documentation, never on behavior Apple doesn't promise. The accessibility minimums (rules 41–45). No private API and no deprecated spellings (rule 13). And nothing a person already has is lost: a look, a feature or a state. A change that breaks one of these is wrong, however it looks.
- **Chosen within Apple's range.** The exact arrangement where Apple gives no single answer: which side a sheet's X sits on, or whether it needs one (rule 16); how much a card holds; how a page combines kit pieces; a custom look on a native control; how a page shows richer content than Apple's apps do. Choose what Apple's current apps do in the same situation, name that example in words ("Maps' Preferences sheet"), and keep one choice across a flow and across Thingforge.
- **Where to look, in order.** SwiftUI's documentation, for what an API does. The [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/), for intent. Apple's current apps, for practice: Alex keeps a private set of reference screenshots of them, which reviews may cite by app and screen but never copy into the repo (rule 14). Apple's sample code. Then our own taste. When the HIG's text and Apple's own apps disagree, the apps show what Apple does in that case, as with the sheet's X, which sits beside a large title on the trailing side.
- **Richer views, built the same way.** A view may go further than Apple's own when it's composed from native parts and kit pieces (rule 2); adapts to the window, the text size, both appearances, Reduce Motion, Reduce Transparency and Increase Contrast; works with the system's behavior rather than overriding it; has one way to build each look (rule 49); and stays legible and calm beside the system's own screens.
- **How a rule is written.** A rule gives its default, the variations Apple's apps allow, and its red lines, and says which parts are Apple's and which are ours. A review treats a break in an exact part as a fix, and a choice within Apple's range as a note that names its example.

**Check:** Review: a PR names the Apple source, or the app and screen it follows, for every choice where Apple is loose.
