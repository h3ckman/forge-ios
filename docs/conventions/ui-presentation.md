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

# Thingforge on iOS: presentation and content

**Status:** Current ([#233](https://github.com/h3ckman/forge-ios/issues/233), [#260](https://github.com/h3ckman/forge-ios/issues/260), [#310](https://github.com/h3ckman/forge-ios/issues/310)) · **Updated:** 2026-12-17 · **Part of:** forge D-63

Presentation and content: sheets, menus, pickers, states, buttons, words, sample data, cards and lists: part of the UI rules, [`ui.md`](ui.md). Read its introduction first; cite these as UI-n.

## Presentation

### 15. One sheet at a time
A sheet may push pages inside its own navigation, but never presents a second sheet over itself. Use detents where the page behind stays useful, and `presentationBackgroundInteraction` when you should keep touching it. ([HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets), [Modality](https://developer.apple.com/design/human-interface-guidelines/modality))
**Check:** Review; the interaction tests, once they exist (planned).

### 16. The sheet's top bar
Where the close X goes follows the title style, as Apple's current apps do. A sheet with a large title: X trailing. A sheet with an inline title, and a task sheet: X leading, a centered title, and the check trailing. A page pushed inside a sheet: the back circle leading, X trailing. A task's pushed step: the back circle leading, Next or Done trailing, and no X; the task's first page keeps its X ([HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)). Where Apple's own apps vary, a variation is allowed, but one flow stays consistent. The X is a way out, not a requirement: a sheet that's part of its page, resting at a detent with a grabber (as Find My's and Maps' are), may leave it out, and every other sheet keeps a visible way to close as well as the swipe. When there is an X, it's `Button(role: .close)` in a `ToolbarItem` with its placement written out: `.topBarTrailing` for trailing, `.cancellationAction` for leading. Apple's guidance is loose here, so this rule is read in spirit (rule 52; [HIG: Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets), [ButtonRole.close](https://developer.apple.com/documentation/swiftui/buttonrole/close)).
**Check:** Review.

### 17. The check stays gray
An editor's check stays gray until its form is valid and changed, then fills with the tint. A task's Next, Begin, Print and Send fill as soon as its form is valid, changed or not: a task opens on defaults that may already be right. Our own rule; the HIG backs one prominent Done on the trailing side ([HIG: Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)), not the gray state.
**Check:** Review; the interaction tests, once they exist (planned).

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
**Check:** Review; the interaction tests, once they exist (planned).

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
User-facing text comes from the String Catalog, as [SWIFT-8](swift.md#8-the-english-text-is-the-key) says. Made-up sample data is UI-54. Our own rule.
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
A card is a look on one of Apple's two containers, never a container of ours: our own rule, as Apple has no card container and its one card API is tvOS's `CardButtonStyle`. A card that only shows something is a `GroupBox` with ForgeUI's card style (`.groupBoxStyle(.card)`); a card that opens something is a `NavigationLink` or `Button` with its card button style (`.buttonStyle(.card)`), so it keeps the system's press, focus, pointer and accessibility. Both take their edge and size from the environment, set once on the container that holds them (our own rule, modeled on `controlSize`). A card is solid (rule 33). Inside a `List` row a card is plain content, and the row gives it its color (`.listRowBackground`). How it's written: SWIFTUI-36–39 ([`swiftui-layout.md`](swiftui-layout.md#cards)).
**Check:** Review; the `kit.card` entry's snapshots.

### 51. A list is a List
Rows of things are a `List`, or a `Form` in settings and editors: `Section`s with titles, rows of `Label` and `LabeledContent`, swipe actions for row actions and `ContentUnavailableView` when it's empty (rule 22). Never stacks of rows with dividers drawn by hand (our own rule): a `List` brings separators, selection, editing, the grouped background and VoiceOver's row navigation ([HIG: Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)). The one exception is a few rows inside a card: ForgeUI's `RowsCard`, its rows laid out with `.cardRow`, and a row that opens something a `Button` or `NavigationLink` with `.buttonStyle(.linkRow)`; a whole page of rows is still a `List`. In a Siri snippet, a widget or a Live Activity the rows go without the card: ForgeUI's `CardRows`, the same rows `RowsCard` puts in its card. The system draws those views' platter, so a card would double it, and a scrolling `List` doesn't suit a glanceable view of fixed size ([HIG: Snippets](https://developer.apple.com/design/human-interface-guidelines/snippets), [HIG: Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets)). The rows and the card are ours; the platter and the size limits are Apple's.
**Check:** Review.

### 54. Sample data is made up
Sample data in the Gallery is ours and made up: never Apple's assets and never a real person's details. Our own rule.
**Check:** Review of `Gallery/Sources/SampleData` and each entry's samples.
