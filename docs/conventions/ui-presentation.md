---
paths:
  - "{App,Gallery}/Sources/**/*.swift"
  - "Extensions/**/*.{swift,xcstrings}"
  - "Packages/{ForgeUI,LiveActivityShared,ModelViewer,CaptureKit}/Sources/**/*.{swift,xcstrings}"
  - "Packages/ForgeTokens/Sources/ForgeTokens/**/*.swift"
  - "App/Resources/Strings/*.xcstrings"
---

# Thingforge on iOS: presentation and content

**Status:** Current ([#233](https://github.com/h3ckman/forge-ios/issues/233), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310), [h3ckman/forge-ios#439](https://github.com/h3ckman/forge-ios/issues/439)) · **Updated:** 2026-12-24 · **Part of:** forge D-63

Presentation and content: sheets, menus, pickers, states, buttons, words, sample data, cards and lists: part of the UI rules, [`ui.md`](ui.md). Read its introduction first; cite these as UI-n.

Each rule's examples, reasons and Apple sources are in [`reference/ui-presentation.md`](reference/ui-presentation.md), under its number.

## Presentation

### 15. One sheet at a time
A sheet may push pages inside its own navigation but never presents a second sheet over itself; use detents where the page behind stays useful, and `presentationBackgroundInteraction` to keep touching it. [More](reference/ui-presentation.md#ui-15)
**Check:** Review; the interaction tests, once they exist (planned).

### 16. The sheet's top bar
The X follows the title style as Apple's apps do (large title: trailing; inline title or task sheet: leading, with a centered title and the check trailing; pushed page: back leading, X trailing; a task's pushed step: no X),
one flow stays consistent, and an X is `Button(role: .close)` with its placement written out (`.topBarTrailing`, `.cancellationAction`). [More](reference/ui-presentation.md#ui-16)
**Check:** Review.

### 17. The check stays gray
An editor's check stays gray until its form is valid and changed, then fills with the tint; a task's Next, Begin, Print and Send fill as soon as its form is valid, changed or not. [More](reference/ui-presentation.md#ui-17)
**Check:** Review; the interaction tests, once they exist (planned).

### 18. Back is a circle; the last step says Done
Back is an icon circle. The last step of a flow drops the X and shows Done. Our own rule.
**Check:** Review.

### 19. Menus grow from their trigger
Menus grow out of their button and shrink back into it without dimming the page; context menus lift the item and dim the rest; destructive items go last, in red; unavailable items stay, dimmed. [More](reference/ui-presentation.md#ui-19)
**Check:** Review.

### 20. Pickers by kind
A few options: a menu in the row; options that need explaining: a pushed list with a footer; visual options: picture cards; instant switches: segmented. [More](reference/ui-presentation.md#ui-20)
**Check:** Review.

### 21. Confirm before you lose something
Discarding changes, deleting and stopping a print ask first, with a confirmation dialog anchored to the button that started it. [More](reference/ui-presentation.md#ui-21)
**Check:** Review; the interaction tests, once they exist (planned).

## Content

### 22. Empty, loading and error
Every content view has empty (`ContentUnavailableView`, with the one action that fills it), loading (the layout kept, rule 47) and error (what happened, and Retry) states. [More](reference/ui-presentation.md#ui-22)
**Check:** Snapshots of each state; in the Gallery, Tune's Sample data (Empty, Busy) and Offline switches.

### 23. Three button weights
Weight comes from the style, never the size: filled (`.borderedProminent`) for the one main action, bordered for secondary choices, borderless for Not Now; never two filled actions competing, and no glass buttons off the control layer (rule 33). [More](reference/ui-presentation.md#ui-23)
**Check:** Review.

### 24. Buttons stack at the bottom
A page's or sheet's main buttons stack full width at the bottom, primary above secondary, with the content fading under them (`safeAreaBar`); side by side only in alerts and small cards. [More](reference/ui-presentation.md#ui-24)
**Check:** Review.

### 25. Every toggle is explained
Every toggle is explained by a footer, or a line under its label. [More](reference/ui-presentation.md#ui-25)
**Check:** Review.

### 26. A privacy note at every first launch and permission
Every first-launch and permission screen says what stays on the device and what doesn't (forge D-24). [More](reference/ui-presentation.md#ui-26)
**Check:** Review.

### 27. Tips teach a control
A popover tip points at the control it teaches, an inline tip sits in the scrolling content with only an X or one link row, and tips appear one at a time, in order, and stay until they're read. [More](reference/ui-presentation.md#ui-27)
**Check:** Review.

### 28. AI output is marked
AI output carries its mark and names its provider, has a Beta capsule where it applies, and offers Report a Concern (forge D-51). [More](reference/ui-presentation.md#ui-28)
**Check:** Review.

### 29. Words from the String Catalog
User-facing text comes from the String Catalog, as [SWIFT-8](swift.md#8-the-english-text-is-the-key) says. Made-up sample data is UI-54. Our own rule.
**Check:** Review.

### 46. A spotlight shows where; a tip teaches how
A spotlight (ForgeUI's `spotlight`) shows where things are on a new or changed screen, at most once and up to about five stops, while a popover tip (rule 27) is the default;
never for what the screen should say itself, never two in a row or mid-task, always with Done or a tap outside, and read stop by stop by VoiceOver. [More](reference/ui-presentation.md#ui-46)
**Check:** Review.

### 47. Loading: Apple's placeholder first, printing in as our own
While something loads every item keeps its place: Apple's `.redacted(reason: .placeholder)` and `ProgressView` first, and a collection may print its items in as our own (`.printingPlaceholder(isLoading:)`);
a custom look says it's custom, how and why, and keeps the still placeholder under Reduce Motion (rule 39). [More](reference/ui-presentation.md#ui-47)
**Check:** Snapshots of the loading state; review with Reduce Motion on; the Gallery's loading entry.

### 50. Cards
A card is a look on `GroupBox` (`.groupBoxStyle(.card)`) to show something or on `NavigationLink` or `Button` (`.buttonStyle(.card)`) to open it, never a container of ours; it's solid (rule 33) and takes its edge and size from the environment ([`swiftui-layout.md`](swiftui-layout.md#cards)). [More](reference/ui-presentation.md#ui-50)
**Check:** Review; the `kit.card` entry's snapshots.

### 51. A list is a List
Rows of things are a `List`, or a `Form` in settings and editors, never rows with dividers drawn by hand; the exceptions are a few rows in a card (`RowsCard`), and `CardRows` with no card in a Siri snippet, widget or Live Activity. [More](reference/ui-presentation.md#ui-51)
**Check:** Review.

### 54. Sample data is made up
Sample data in the Gallery is ours and made up: never Apple's assets and never a real person's details. Our own rule.
**Check:** Review of `Gallery/Sources/SampleData` and each entry's samples.
