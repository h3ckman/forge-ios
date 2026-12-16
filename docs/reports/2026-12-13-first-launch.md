# A shorter first launch: before and after

_2026-12-13 ([h3ckman/forge-ios#196](https://github.com/h3ckman/forge-ios/issues/196)). Frozen report: not updated after today. Its corrections are folded into the kept-current docs and decisions once; this file stays as the record of why._

## Verdict
The welcome was five screens. Now it is one: the app's icon, three rows, the privacy line and Continue. It's full screen at compact width and a form sheet at regular width. AI, the printer and tips are no longer asked at launch; each is asked where it's first needed ([plan](../plans/done/first-launch.md), forge D-49 2026-12-13). It follows the round-2 first-launch mockups in spirit. Where they differ from Apple's guidelines, the guidelines win, as the plan lists. The pictures are the snapshot references at each layout class (`App/Tests/Snapshots/welcome-*.png`), scaled down.

## Screen by screen
| | Before | After |
|---|---|---|
| **8.1 Welcome**, iPhone | ![Before](2026-12-13-first-launch/before-compact.png) A flame in a halo, a badge, one paragraph, *Set up Thingforge*, *Just start*, *Learn more* | ![After](2026-12-13-first-launch/after-compact.png) The app icon, three rows (the tabs' own symbols), the privacy line with Learn more, one **Continue** pinned at the bottom |
| **8.2 AI** | ![Before](2026-12-13-first-launch/before-ai.png) Step 1: three choices as custom cards | Not asked. The default (Automatic) stays on the device. Create offers Thingforge's model with its size the first time AI would answer (`localModelPrompt`), and Settings › AI has every choice |
| **8.3 Printer** | ![Before](2026-12-13-first-launch/before-printer.png) Step 2: *Find my printer* or *Export only* | Not asked. The Printer tab's empty state has one prominent button ([#194](https://github.com/h3ckman/forge-ios/pull/194), [picture](2026-12-12-hig-audit/printer-before-after.png)). iOS asks for local-network access only from there |
| **8.4 Tips** | ![Before](2026-12-13-first-launch/before-tips.png) Step 3: *Show tips* or *No tips* | Not asked. Tips are on, each shows once, and Settings › Help › Show tips turns them off |
| **8.5 Summary** | ![Before](2026-12-13-first-launch/before-end.png) What was chosen, where projects save, *Finish* | Gone: nothing is chosen any more |
| **8.6 First tab** | The tip read "Start anywhere" | ![After](2026-12-13-first-launch/after-first-tab-tip.png) The mockup's words, "Each tab works on its own", once, after the welcome closes. No print bar when nothing is printing |
| **8.7 iPad**, medium (744 pt) | ![Before](2026-12-13-first-launch/before-expanded.png) Full screen at every size | ![After](2026-12-13-first-launch/after-medium.png) A form sheet over the dimmed window |
| Expanded (1180 pt) | | ![After](2026-12-13-first-launch/after-expanded.png) |
| Large accessibility text | ![Before](2026-12-13-first-launch/before-compact-ax-text.png) | ![After](2026-12-13-first-launch/after-compact-ax-text.png) The rows and the privacy line scroll; only Continue stays pinned |
| iPhone landscape | ![Before](2026-12-13-first-launch/before-compact-height.png) | ![After](2026-12-13-first-launch/after-compact-height.png) A smaller icon and top margin; the rest scrolls |
| Reopened from Settings › Help | (the same walkthrough) | ![After](2026-12-13-first-launch/after-reopened.png) The button reads **Done** |

## Findings
1. The first device test (§9) found small custom capsules and tiny footnotes. These are gone. The only buttons are a standard `.borderedProminent` Continue at the large size and a footnote-size Learn more link. The text uses Dynamic Type styles (headline, subheadline, footnote, never caption). (verified: the snapshots above)
2. Pinning the privacy line with Continue left too little room at large text and in landscape. Only Continue is pinned now; the privacy line scrolls with the rows. (verified: `welcome-compact-ax-text`, `welcome-compact-height`)
3. The Spotlight suite's `Tips.showAllTipsForTesting()` carried over into the Discover snapshots, which depended on test order. Discover's test now hides tips first. The first-tab tip picture above comes from that run. (verified: two full runs of the guides suites)
4. The iPad form sheet is checked by snapshots that stage it over a dimmed window at 744, 1180 and 1366 pt. It wasn't seen live on an iPad simulator because the Mac had no memory for another simulator; check it at the next device checkpoint. (not verified live)

## What to change
| Proposal | Where it lands |
|---|---|
| One welcome screen; setup asked where it's needed | forge D-49 (2026-12-13 update), [`components.md`](../ui/components.md) |
| Hero steps with `rows` | forge `design/app-guides/README.md`, `design/components/walkthrough-sheet.md` |
| Look at the form sheet on a real iPad | next device checkpoint |
