# Phase 0 baseline: the Gallery and the kit on Apple's conventions

_2026-12-16 ([h3ckman/forge-ios#289](https://github.com/h3ckman/forge-ios/issues/289), [h3ckman/forge-ios#251](https://github.com/h3ckman/forge-ios/issues/251)). Frozen report: not updated after today. Its corrections are folded into the kept-current docs and decisions once; this file stays as the record of why._

## Verdict
The UI overhaul's Phase 0 · Baseline ([plan](https://github.com/h3ckman/forge/blob/main/docs/plans/done/ui-overhaul/00-phase-0.md), UO-1 to UO-18) brought the Gallery app and the ForgeUI kit onto Apple's conventions without losing a look or a feature. The Ship gate (UO-9) ran the checks that speed mode deferred: the full `Forge` test plan, every changed snapshot looked at and confirmed by the conventions lead, and the lead's simulator checklist. It fixed every real break under rule 52 ([`docs/ui-rules.md`](../conventions/ui.md)) in [#294](https://github.com/h3ckman/forge-ios/pull/294). This report freezes the accepted look at the commit the `design/baseline` tag points to: the contact sheets below are the committed snapshot references, plus the combinations the matrix doesn't commit, rendered from the same commit. They are what Thingforge's Phase 1 screens copy.

## The contact sheets
Made with [`tools/contact-sheets/`](../../tools/contact-sheets/README.md) at commit `316a559`. One row per entry, its default variant and state; each frame is labeled with the entry, variant, class, appearance and theme. iPhone in Light is the System theme (the matrix's choice); every other column is Thingforge's. Frames marked "rendered for the report, not a test reference" come from `ContactSheetRenderTests` at the same commit (iPad in Dark, iPad in Light where the matrix draws no iPad picture, and the largest text size). They weren't reviewed as references: the conventions lead's scan of them goes to the follow-ups.

| Section | Light and Dark, iPhone and iPad | The largest text size |
|---|---|---|
| Navigation | [01-navigation.jpg](2026-12-16-phase-0-baseline/01-navigation.jpg) | [01-navigation-ax5.jpg](2026-12-16-phase-0-baseline/01-navigation-ax5.jpg) |
| Lists & rows | [02-lists-rows.jpg](2026-12-16-phase-0-baseline/02-lists-rows.jpg) | [02-lists-rows-ax5.jpg](2026-12-16-phase-0-baseline/02-lists-rows-ax5.jpg) |
| Collections & cards | [03-collections-cards.jpg](2026-12-16-phase-0-baseline/03-collections-cards.jpg) | [03-collections-cards-ax5.jpg](2026-12-16-phase-0-baseline/03-collections-cards-ax5.jpg) |
| Status & data | [04-status-data.jpg](2026-12-16-phase-0-baseline/04-status-data.jpg) | [04-status-data-ax5.jpg](2026-12-16-phase-0-baseline/04-status-data-ax5.jpg) |
| Forms & input | [05-forms-input.jpg](2026-12-16-phase-0-baseline/05-forms-input.jpg) | [05-forms-input-ax5.jpg](2026-12-16-phase-0-baseline/05-forms-input-ax5.jpg) |
| Menus & pickers | [06-menus-pickers.jpg](2026-12-16-phase-0-baseline/06-menus-pickers.jpg) | no entry changes layout |
| Presentations | [07-presentations.jpg](2026-12-16-phase-0-baseline/07-presentations.jpg) | [07-presentations-ax5.jpg](2026-12-16-phase-0-baseline/07-presentations-ax5.jpg) |
| Feedback & teaching | [08-feedback-teaching.jpg](2026-12-16-phase-0-baseline/08-feedback-teaching.jpg) | [08-feedback-teaching-ax5.jpg](2026-12-16-phase-0-baseline/08-feedback-teaching-ax5.jpg) |
| Glass & overlays | [09-glass-overlays.jpg](2026-12-16-phase-0-baseline/09-glass-overlays.jpg) | [09-glass-overlays-ax5.jpg](2026-12-16-phase-0-baseline/09-glass-overlays-ax5.jpg) |
| Media & capture | [10-media-capture.jpg](2026-12-16-phase-0-baseline/10-media-capture.jpg) | [10-media-capture-ax5.jpg](2026-12-16-phase-0-baseline/10-media-capture-ax5.jpg) |
| Glance | [11-glance.jpg](2026-12-16-phase-0-baseline/11-glance.jpg) | [11-glance-ax5.jpg](2026-12-16-phase-0-baseline/11-glance-ax5.jpg) |
| The app's screens | [12-app.jpg](2026-12-16-phase-0-baseline/12-app.jpg) (its committed references, every layout the tests draw) | |

**Window sizes, live.** The matrix draws `native.window-sizes`' Expanded and Large without their sidebar column; the live page shows it (iPad Pro 13", iOS 27.2). The live pictures are the baseline for that entry: [all four](2026-12-16-phase-0-baseline/live-window-sizes-all.jpg), [Expanded](2026-12-16-phase-0-baseline/live-window-sizes-expanded.jpg), [Large](2026-12-16-phase-0-baseline/live-window-sizes-large.jpg). At medium (600–839 pt) iOS lays the list over a dimmed detail even with the balanced style, as Mail does in portrait.

**Capture in Dark and with the flash on.** [The camera placeholder](2026-12-16-phase-0-baseline/live-camera-dark-flash-off.jpg) keeps its controls white in Dark; [with the flash on](2026-12-16-phase-0-baseline/live-camera-dark-flash-on.jpg) only the flash takes the tint (rule 48).

## Findings
1. **The baseline holds** 196 Gallery entries in 11 sections and the app's screens, every look, variant, state and feature from before the wave (verified: the snapshot matrix, 1,171 cases, and `GalleryRenderTests`, 1,950 cases under both themes).
2. **The first full run hid half the matrix.** A tint that referred to itself (`.captureBadge(.on)` setting `.tint(.tint)`) crashed the test process at case 647 of 1,171, before the first kit entry, and xcodebuild reported it as one failed test. Fixed (da5ee24); `GalleryRenderTests` now renders every case under both themes so a crash can't come back or hide (verified: the bad tint put back crashes it). The 99 kit pictures were compared for the first time after the fix.
3. **Every changed snapshot was confirmed before re-recording:** the app's 8 (including #251's five sign-in-tip pictures; this Mac draws like CI's nightly), 66 from the first pass, the 99 kit pictures, and the fixes' own (verified: reference, new and difference side by side, each confirmed by the conventions lead).
4. **Real breaks fixed (rule 52):**
   - Content lost: Context menus' fourth printer and footer and Keyboard shortcuts' Find and Settings (Lists clipped at their stage heights); Collection Browser's marks dropping every word; the layer scrubber's bubble showing at rest without glass.
   - Close buttons outside a toolbar drew the word "Close" in a glass circle.
   - Glass in states broke its labels a letter to a line on a phone, in the references since 0b; this report's sheets showed it (316a559).
   - Rich Rows, Content States, Settings Form and Window sizes never opened (a navigation stack inside the entry page's); now whole-screen entries.
   - Accessibility: tiles' label and selected trait, ring and shutter labels, menu chips' traits, the masonry grid's reading order, 44 pt targets, loading rows that opened, the inspector's sections that never collapsed (now `DisclosureGroup`), card grids at the accessibility sizes.
   - Color: `\.tintColor` is a concrete color, and below the root no view passes a nil tint or sets one on a view whose tint doesn't change, except the Appearance stage, which shows that limit; `.tint(nil)` there is under test in [#260](https://github.com/h3ckman/forge-ios/issues/260) (rule 53, [#290](https://github.com/h3ckman/forge-ios/pull/290), [#292](https://github.com/h3ckman/forge-ios/pull/292), [#293](https://github.com/h3ckman/forge-ios/pull/293)); capture surfaces keep their controls white (rule 48); scrims under clear glass over bright media (rule 33); controls on tinted glass take the label color (rule 41).
   - Lock Focus shows its words, as Camera does (the conventions lead's call).
5. **The checklist** (the conventions lead's, from #260 and #266–#288), checked on simulators:

   | Area | Result |
   |---|---|
   | Motion: Reduce Motion (states fade, nothing decorative moves, live numbers update), editor covers' zoom, the model page's title | pass |
   | Glass and look: chips' glass tint, tool buttons, `InstructionCapsule` at 44 pt, `MediaCard`'s Play, the glass card's `.solid` and text on art, rows that open editors | pass; scrubbers read as a group, not one bar (note) |
   | Window sizes as the system split view and inspector | fixed (whole-screen); matrix-only gap, see above |
   | Sheets' X by title style (rule 16), the adaptive panel, `ImageCardRow`'s clip | pass after the close-button fix |
   | VoiceOver: hold-to-confirm, the series shutter, selection traits, swatches, progress and symbol labels, `MediaCard`'s action, masonry order, the large content viewer, Tips' actions | pass or fixed |
   | Accessibility sizes, for these items only: fixed-minimum grids, `FlowLayout`, `NumberEntry`, fixed-height stages, card grids, `TemperatureChart`, `CollectionSamples` | pass or fixed; other entries break at the largest size ([#298](https://github.com/h3ckman/forge-ios/issues/298)) |
   | 44 pt targets: menu circles, `FlowAction`, More, Copy | pass or fixed |
   | `Section(isExpanded:)` in a `Form`; `Slider`'s value label | fixed (`DisclosureGroup`); answered (it speaks the raw value, so entries keep their own) |
   | Theme switch changes only the color; appearance reaches sheets, popovers, alerts and the share sheet; Grayscale | pass; the share sheet shows no accent (system UI) |
   | Scenes: Settings from each tab root, the plate, Create and capture covers | pass |
   | Add Printer's Color row | fixed (the dot shows) |
   | Kit strings translate (K1) | pass (all 76 resolve to ForgeUI's bundle; no test language yet) |
   | Increase Contrast and Reduce Transparency | pass |
   | R6: chips, mode strip, tool palette, capture tray; untagged chips | pass; fixed (untagged chips read as text) |
   | `HorizontalMenu`'s stale tapped chip | pass |

   **Not checked live:** R6's accessibility identifiers through the chip's `Toggle` (no UI tests yet); `.help` tooltips with a pointer; Siri snippets in Siri; the iPad sidebar narrowing; and for the floating scene control, VoiceOver's first focus, the iPad medium width and Full Keyboard Access.
6. **Alex's picks:**
   - The close X on Settings and Tune stays trailing (large titles, rule 16).
   - Whole-screen scenes get a floating control in place of the strip: a glass circle that fades when idle, opens to Close, Tune and the scene's name with one tap, and can be dragged to a corner it remembers.
   - The Settings button on the tab roots: **decided: leading** (Alex, 2026-12-16), in the navigation bar as the Gallery's chrome has it; Apple's account button is trailing.

## What to change
| Proposal | Where it lands |
|---|---|
| The floating scene control as native `Menu` content in a corner container, right after the baseline | [#295](https://github.com/h3ckman/forge-ios/issues/295) |
| Snapshot suites report how many cases they compared, so a crash can't cut the matrix short unnoticed; text-only changes can pass under the 2 % tolerance | [#296](https://github.com/h3ckman/forge-ios/issues/296) |
| The matrix draws Window sizes without its sidebar at Expanded and Large; the live pictures show a white band above the windows | a follow-up issue |
| The largest-text sheets show layout breaks in about 20 entries: Live Values' Heat and Cool and Capsule Label's Dark glass and Scrim wrap a letter to a line, Status Hero's ring tiles overlap, Symbol Language's labels are cut, "Not connected" is clipped, and more; some frames look like harness artefacts (sheets not taking the AX5 size, Quick Look blank, some iPad presentations). The conventions lead's scan lists them | [#298](https://github.com/h3ckman/forge-ios/issues/298) |
| The snapshot window sets no `tintColor`, so UIKit-drawn controls in System-theme pictures may take the app's accent (`TestSupport/Snapshot.swift`); that column may need re-rendering | under test in [#260](https://github.com/h3ckman/forge-ios/issues/260) |
| Declare which entries change at the accessibility sizes on the entry, as `branchesAtRegularWidth` is, for the contact sheets | `tools/contact-sheets/` |
| Snapshot timing under load: alerts presented late failed three cases once | [`docs/snapshot-tests.md`](../ui/snapshot-tests.md) |
| Simulating dichromacy with public API | [#278](https://github.com/h3ckman/forge-ios/issues/278) |
| The conventions lead's notes: settings-form's layer height wraps at phone width; a header-less `RowsCard` pads its first and last rows loosely; the status accessory's large content viewer shows the title only; kit.action-button's full-width "Not Now" under 44 pt; native entries' redacted loading states expose unlabeled buttons (rule 47) | the next wave's plan |
