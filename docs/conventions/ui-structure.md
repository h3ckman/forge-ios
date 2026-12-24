---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.{swift,xcstrings}"
  - "Packages/{ForgeUI,LiveActivityShared,ModelViewer,CaptureKit}/Sources/**/*.{swift,xcstrings}"
  - "Packages/ForgeTokens/Sources/ForgeTokens/**/*.swift"
  - "App/Resources/Strings/*.xcstrings"
---

# Thingforge on iOS: structure

**Status:** Current ([#233](https://github.com/h3ckman/forge-ios/issues/233), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310), [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)) · **Updated:** 2026-12-24 · **Part of:** forge D-63

Structure: what iOS gives, the kit, the shell, and how to read Apple: part of the UI rules, [`ui.md`](ui.md). Read its introduction first; cite these as UI-n.

Each rule's examples, reasons and Apple sources are in [`reference/ui-structure.md`](reference/ui-structure.md), under its number.

## Structure

### 1. iOS is the base
Use SwiftUI's controls, styles, colors, text styles, materials and glass as they come, and never redraw or imitate a control iOS has: one that needs another look keeps iOS's control and its style protocol (rule 49). [More](reference/ui-structure.md#ui-1)
**Check:** Review; the no-literals lint, `SourceLintTests.noLiterals`.

### 2. Kit first
A screen is built only from native controls and ForgeUI's components and patterns; a piece the kit lacks goes into ForgeUI and the Gallery first, and kit pieces take plain values, never app models. [More](reference/ui-structure.md#ui-2)
**Check:** Review; `RegistryTests.everyPublicStyleHasAnEntry` for styles; a registry check for every other ForgeUI component, once it exists (planned).

### 3. iPhone and iPad together
Every screen has iPhone and iPad layouts, laid out by its window, never the device: Apple's size class decides the structure, and our four layout classes (`WorkspaceLayout`, never called size classes) decide density inside a column. [More](reference/ui-structure.md#ui-3)
**Check:** Snapshots at iPhone and iPad.

### 4. The shell
Discover, Create, Library, Printer and Search sit in the floating tab bar (a sidebar on iPad, `.sidebarAdaptable`), with Search in its own circle (rule 11) and the bar shrinking on scroll (`minimizesTabBarOnScroll()`); Settings opens from a toolbar button, never a tab. [More](reference/ui-structure.md#ui-4)
**Check:** Review.

### 5. Tabs only navigate
A tab never runs an action and is never hidden or disabled because its content is missing (its page shows an empty state, rule 22); a tab's badge marks what needs attention, never a count of new things. [More](reference/ui-structure.md#ui-5)
**Check:** Review.

### 6. Live status lives in the bar
Status that runs while you do other things, such as a print, sits in the tab bar's bottom accessory (`tabViewBottomAccessory`), shows less inline beside the minimized bar, and opens its live page. [More](reference/ui-structure.md#ui-6)
**Check:** Review.

### 7. Detail pages and editors
Detail pages float their controls over the content with no bar; editors open as a full-screen cover that zooms from where they started and closes with an X, and only such a modal hides the tab bar. [More](reference/ui-structure.md#ui-7)
**Check:** Review.

### 8. Setup and settings are sheets
Setup flows and settings open as sheets with their own navigation, so the page behind keeps its place. Our own rule.
**Check:** Review.

### 9. Live status in the subtitle
A page's live state goes in the subtitle under its large title (`navigationSubtitle`), for example "Printing · 42%". Our own rule.
**Check:** Review.

### 10. Row ends
↗ for a row that leaves the app, › (the system's disclosure indicator) for a row that goes somewhere in it, and nothing for a read-only value. [More](reference/ui-structure.md#ui-10)
**Check:** Review.

### 11. Search
Search is its own tab in its own circle at the bar's trailing end (`Tab(role: .search)`, `searchTabInOwnCircle()`), its field in one place by size class ([SWIFTUI-49](swiftui-navigation.md#49-one-global-search-field-in-one-place-by-size-class)), focused at once on tap,
with recent searches and suggestions before anything is typed, and the system's scopes, tokens and suggestions. [More](reference/ui-structure.md#ui-11)
**Check:** Review.

### 12. Select mode
In select mode the title becomes the count, and the bottom actions wake when something is selected. Our own rule, modeled on Photos and Files.
**Check:** Review.

### 13. Built to last
Compose Apple's parts and copy none of Apple's sizes: outer shapes take radius tokens and inner ones are concentric, workarounds and `#available` branches live only in ForgeUI's `Kit/Adaptations.swift`, and nothing uses private API, UIKit's view hierarchy or a deprecated spelling ([SWIFTUI-17](swiftui.md#17-never-a-spelling-from-the-left-column)). [More](reference/ui-structure.md#ui-13)
**Check:** The build (hard deprecations are errors); the spelling lint, `SourceLintTests.noOldSpellings`, and the private-API lint, `SourceLintTests.noPrivateAPI` (`._name` after anything but `self`; `_UI…`, `_NS…` and `_SwiftUI…` names; `_printChanges()`; `NSClassFromString`, `NSSelectorFromString`, `.value(forKey: "…")`), in ForgeUI and the Gallery, and the repo check's `rules` check (`scripts/check.repo.sh`) in `App/`, `Extensions/` and the other UI packages; the yearly pass on each new iOS beta, from the Gallery's snapshots.

### 14. Apple's kit stays private
Nothing from Apple's UI kits goes into git (no renders, no component or color-variable names, no measured values); our values come from the SDK, the public HIG or our own design, and say which. [More](reference/ui-structure.md#ui-14)
**Check:** Review.

### 49. Extend a native control before building one
A control that needs another look or behavior keeps iOS's control and changes through its style protocol or modifiers, built from scratch only when neither can (said in its doc comment);
one `<What><Kind>Style` per look, public ones in ForgeUI `Kit/Styles/` with a Gallery entry, keeping `configuration.label` for VoiceOver. [More](reference/ui-structure.md#ui-49)
**Check:** Review; `RegistryTests.everyPublicStyleHasAnEntry` in the Gallery's tests.

### 52. Follow Apple in spirit
Apple's guidance is always weighed and read for its intent: exact where Apple is exact (how a thing is built, documented API behavior, the accessibility minimums, no private API, nothing lost),
and where it's loose, chosen within what Apple's current apps do, naming the example followed. [More](reference/ui-structure.md#ui-52)
**Check:** Review: a PR names the Apple source, or the app and screen it follows, for every choice where Apple is loose.
