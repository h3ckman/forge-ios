# The design baseline: the Gallery's showcase

_2026-12-18 ([h3ckman/forge-ios#326](https://github.com/h3ckman/forge-ios/issues/326)). Frozen report: not updated after today. Its corrections are folded into the kept-current docs and decisions once; this file stays as the record of why._

## Verdict
Alex signed off the design baseline on 2026-12-18, and the tag `design/baseline` marks it on `ed466e0`. These sheets show the Gallery app and the ForgeUI kit at that commit, from the pictures the final verifier took on real iOS 27.2 simulators: nine of the eleven areas complete, every scene right to left and at AX5, and the live re-test's moments. Media & capture and Glance have no full capture (below). The full set of 14 sheets, each with its caption, is on the [Design baseline pre-release](https://github.com/h3ckman/forge-ios/releases/tag/design%2Fbaseline); this page keeps five.

## What was checked
- **The pictures:** taken at `a537f4a` with [`tools/gallery-looks`](../../tools/gallery-looks/README.md), which drives the Gallery on simulators as a person sees it: iPhone 18 Pro Max (440 pt, compact), iPad Pro 11 (834 pt, medium) and iPad Pro 13 (1032 pt, expanded), portrait, the Thingforge theme. The two commits between `a537f4a` and the tag change tests only ([#357](https://github.com/h3ckman/forge-ios/pull/357), [#361](https://github.com/h3ckman/forge-ios/pull/361)), so the Gallery's code is the one tagged.
- **The capture:** 2,686 looks over nine areas at the area matrix (default, text sizes, every variant and state, the glass checks), the ten scenes right to left and at AX5 on every device, and 29 live items driven by hand. Every frame was checked for blanks and for the Gallery quitting; none is left.
- **The checks at the same commit:** the Gallery and the app build, the fast suites, every entry rendering (1,951 runs), the packages, the repo check and the full snapshot plan pass (the two chart tint shifts were re-recorded in #357).
- **The verdicts:** the conventions review's area verdicts on [h3ckman/forge-ios#260](https://github.com/h3ckman/forge-ios/issues/260), and the director's rulings on the live items on #326.

## Findings
1. **The scenes read as iOS 27 screens** at every window size, in Light and Dark. Here Discover, Library, the printer dashboard and the model page; the release's sheet has all ten, with Capture and Ask Siri right to left, the only capture of their areas' default looks.

   ![Four scenes, iPhone and both iPads, Light and Dark](2026-12-18-gallery-baseline/10-scenes.jpg)

2. **Glass and materials:** glassEffect and the glass button styles over their photo backdrop in Light and Dark, then over a busy texture and a dark photo with Increase Contrast on; the last row is content scrolled under glass, from the live re-test. The release's sheet adds morphing, materials, concentric shapes and background extension.

   ![Glass and materials over photos and scrolling content](2026-12-18-gallery-baseline/11-glass-and-materials.jpg)

3. **The printer dashboard** keeps its layout from 440 to 1032 pt, at XXXL and AX5 text, and right to left. Landscape iPad (1376 pt) wasn't captured: a script can't turn an iPad's window.

   ![The printer dashboard across window sizes](2026-12-18-gallery-baseline/12-printer-dashboard.jpg)

4. **Accessibility:** five scenes at AX5 and right to left; glass with Increase Contrast; the prominent button's white label at 5.89:1 in Dark with Increase Contrast. At AX5, Add a Printer breaks words mid-line and Library's and Settings' subtitles truncate: Phase 1 notes. Not captured: Increase Contrast outside Glass & overlays, Bold Text, Reduce Motion, VoiceOver.

   ![Accessibility: AX5, Increase Contrast, right to left](2026-12-18-gallery-baseline/13-accessibility.jpg)

5. **Live moments:** the canvas editor's sheet at its large detent, a popover over a sheet, frames of two glass morphs from screen recordings, a menu opening, a dialog growing from its button, a held glass control. Not captured: a sheet mid-drag.

   ![Live moments](2026-12-18-gallery-baseline/14-live-moments.jpg)

6. **Two areas have no full capture.** Media & capture stopped at 492 of 1,219 looks (pictures only, no sheets), and Glance (widgets, StandBy, Live Activities; 206 looks) wasn't taken, both at Alex's call. Neither has a sheet here; view them live in the Gallery.

7. **Left out as broken or open:** no blank frame or crash screen was left in the capture. The live items that failed are left out of every sheet: 6 (no X on pushed form-sheet steps), 7 (the iPhone popover form), 8 (no trailing check on two sheets), 9 (alert Cancel not bold), 11 (the task sheet's swipe discards without asking), 18 (iPad 834's variant chip off screen), and 23, 25 and 26 (the stop dialogs, iOS 27's own controls). So are the canvas editor's smallest and medium detents, each with an open note (the mode switch over the list's header; the plate glowing through the sheet).

## What to change
| Proposal | Where it lands |
|---|---|
| Capture Media & capture and Glance at the area matrix, from the in-process screen check | the screen check's plan, after the tag |
| The AX5 breaks in Add a Printer, Library and Settings | the Phase 1 list on #326 |
| A landscape iPad and a sheet mid-drag, by hand | the next live pass |
