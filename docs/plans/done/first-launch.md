# Plan: a shorter first launch ([h3ckman/forge-ios#196](https://github.com/h3ckman/forge-ios/issues/196))

**Status:** done (2026-12-13) · **Updated:** 2026-12-13

**Outcome:** built as planned, with no step kept. The welcome is one screen, a form sheet at regular width; AI, the printer and tips are asked where they're first needed. It lives in forge D-49 (2026-12-13), forge `design/app-guides/welcome.json` and [`components.md`](../../ui/components.md). Before and after: [`reports/2026-12-13-first-launch.md`](../../reports/2026-12-13-first-launch.md). Not seen live on an iPad yet.

**Goal:** first launch is one welcome screen in Apple's own style, a full-screen sheet on iPhone and a form sheet on iPad, and every choice the old walkthrough asked (AI, printer, tips) is asked where it's first needed. Someone can be in Discover with one tap, and nothing in the first minute asks them to decide anything (D-24, D-36).

Part of [`navigation-rework.md`](../navigation-rework.md). The forge side is [h3ckman/forge#112](https://github.com/h3ckman/forge/issues/112).

## What it follows
The round-2 first-launch mockups ([`8.1`–`8.7`](../../mockups/navigation-rework/round-2/08-first-launch/)) and round 3's [`8.6`](../../mockups/navigation-rework/round-3/08-first-launch/8.6-first-tab-with-a-tip.html) and [`8.7`](../../mockups/navigation-rework/round-3/08-first-launch/8.7-ipad-welcome-sheet.html), **in spirit**: their tone (short, plain, "if you want it", nothing needs an account), their order (what Thingforge is, then choices, then the first tab with one tip), and what they offer. Where a mockup and Apple's Human Interface Guidelines disagree, the guidelines win; each case is in the last column below.

The guidelines that decide it (HIG › Onboarding, Launching, Managing accounts):
- **Onboarding is optional and brief**: teach through the app itself, not a tutorial up front; let people get to content at once.
- **Defer setup**: ask for a preference or permission when the feature first needs it, with the reason in front of the person, not in a list at launch.
- **Prefer defaults that work** over asking: every default here is already on-device and private.
- **On iPad, a modal of this size is a form sheet**, not a full-screen cover.

## Screen by screen
| Mockup | Today (in the app) | After | Where the guidelines win, and why |
|---|---|---|---|
| **8.1** Welcome: icon, title, "Runs on your device", one paragraph, *Set Up Thingforge* and *Just Start*, "Setup takes three optional steps" | Hero step: a flame in a glowing halo, the title, badge, paragraph, *Set up Thingforge*, *Just start*, *Learn more* | **One screen.** The app icon (from forge `design/brand/icon/`) over **Welcome to Thingforge**; three rows, each a symbol, a bold title and one line: **Discover** (find models to print), **Create** (make a part from a photo, a measurement or a description), **Slice and print** (on this device, to your printer or a file); then the privacy line *Nothing leaves this device unless you choose, and nothing needs an account*, with a **Learn more** link to the Privacy help page; and one **Continue** button (`.borderedProminent`, `.controlSize(.large)`). Plain `Label`s and system fonts at Dynamic Type sizes; scrolls at large text and in landscape. | The mockup's two buttons lead into setup steps; the guidelines say defer setup, so there's one way forward. The feature rows replace the paragraph: Apple's own apps' welcome screens list what the app does as rows, which reads faster and carries the three tabs' jobs. The flame halo goes; the app icon is the mark. |
| **8.2** AI: *This device's model* or *No AI* | Step 1 of up to 3: Thingforge's model (with download size), Apple's model, No AI | **Not asked at launch.** The default stays *Automatic* (Apple's model where the device has it, all on device, D-51). The first time Create's AI would answer, it already offers Thingforge's model with its size (`localModelPrompt`, D-51's "at first use, never at launch"); Create's AI control (Off · Help · Lead) and its first-use tip `create.aiControl` explain it; Settings › AI has every choice, *No AI* included. | Defer setup. The mockup's choice is between two answers that both keep everything on the device, and the default is the private one, so asking costs a decision and buys nothing. |
| **8.3** Printer: *Find My Printer* or *Export Only*, *Skip* | Step: *Find my printer* (opens Add Printer) or *Export only* | **Not asked at launch.** The Printer tab's empty state is where it's asked: one sentence and one prominent button ([#194](https://github.com/h3ckman/forge-ios/pull/194)), with *Set Up a Printer* beside it; the local-network permission is asked only from there. Export needs no setup: it's the default with no printer. | Defer setup, and ask for the local-network permission in context. The mockup itself says "iOS asks to use the local network only now"; the Printer tab is that moment. |
| **8.4** Tips: one switch and an example | Step: *Show tips* or *No tips* | **Not asked.** Tips are on by default; each one is dismissible and shows once (TipKit). Settings › Help › **Show tips** turns them all off, as it does today. | Prefer defaults that work. A question about tips before seeing one is the up-front tutorial the guidelines warn about. |
| **8.5** Done: the summary, where projects save | The summary, the footer about the projects folder, *Finish* | **Gone**: with nothing chosen there is nothing to summarise. Where projects save is shown where it matters: Library's title menu and the note after the first save (D-12 rev 6). The mockup's line says iCloud Drive; the app saves *On My iPhone › Thingforge* first (D-12 rev 6), so that line would be wrong anyway. | Not a disagreement: the screen has no job left. |
| **8.6** First tab with a tip, "Each tab works on its own"; round 3 with no current-print bar | `tour.start` inline at the top of Discover after the welcome closes, titled "Start anywhere"; the print bar already hides with no job | **Kept**, with the mockup's words: title **Each tab works on its own**, message *Find models here, make your own in Create, keep them in Library. None needs the others.* Shown once, after the welcome closes; no current-print bar when nothing prints (already true, `PrintBarVisibility`). | The mockup's tip points at the tab bar; TipKit can't anchor a popover to the system tab bar's items, so it stays an inline tip at the top of Discover (TipKit's standard inline tip). |
| **8.7** iPad: the welcome as a form sheet over Discover | Full screen on every size class | **Form sheet** (`.sheet` with `.presentationSizing(.form)`) whenever the width is regular (iPad full screen and wide Split View); **full-screen sheet** when it's compact (iPhone, narrow iPad Split View and Slide Over). Laid out by size class, never by device (D-25). | Agrees with the guidelines. The sheet can't be swiped away by accident (`interactiveDismissDisabled` until Continue), as the mockup's sheet had no handle. |

**Reopening:** Settings › Help › *Welcome to Thingforge* opens the same screen, as a form sheet on regular widths, with **Done** in place of Continue.

**Accessibility:** the rows are one VoiceOver element each (title, then line); the icon is hidden from VoiceOver; the title is a header; Reduce Motion has nothing to reduce (the halo's glow goes).

## The case for keeping a step, and why not
Round 2 kept three optional steps, and a short printer step is the strongest case: someone who came for their printer wants it set up first. But the Printer tab is one tap away, its empty state is now a single clear button, and the local-network prompt reads better there than on a welcome screen. AI is the next case (it's the most "Thingforge" choice), but the default is already the private answer and Create asks about the download at the moment it matters. So **no step is kept**. If Alex prefers, the one alternative worth having is a secondary **Set Up a Printer** button under Continue that closes the welcome on the Printer tab's setup; it adds a second button for a minority path, so the plan leaves it out.

## Changes
**forge** ([#112](https://github.com/h3ckman/forge/issues/112))
- `design/app-guides/welcome.json`: one hero step with `rows` (symbol, title, message) and the privacy line; `finishEarly`, `outro`, `footer` and the AI, printer and tips steps go. The hero's `next` becomes *Continue*.
- The guides schema and `README.md`: hero steps gain `rows`; the facts `setup.ai`, `setup.printer`, `setup.tips` and the actions `ai.useForgeModel`, `ai.useDeviceModel`, `ai.off`, `printer.add` leave the list the app must implement (no guide uses them); `printer.exportOnly`, `discover.openSources`, `guides.showTips`/`hideTips` stay.
- `tour.start.json`: the mockup's title and message.
- `design/components/walkthrough-sheet.md`: the hero with rows, and how it's presented per size class.
- **D-49**: the first-launch path rewritten: one welcome screen (what Thingforge is, three rows, the privacy line, Continue); AI, printer and tips asked at first use; links to model sites only when a feature uses them (unchanged); the tour as tips on real screens (unchanged). Status line and its row in `decisions/README.md`. D-12 rev 6 and D-51 already say "ask at first use"; they need no change.

**forge-ios** (#196)
- `WalkthroughSheet`'s hero: the app icon, the rows, standard buttons; `HeroMark` goes.
- `WelcomeOnFirstLaunch` and Settings › Help: form sheet on regular width, full screen on compact.
- `ForgeGuides`: the welcome's actions, screen and facts that nothing uses any more go; the synced content refreshed (`Packages/ForgeUI/sync-app-guides.py`).
- Tests: `AppGuidesTests` updated (one step, no setup facts); snapshots of the welcome at compact, compact height, medium, expanded, large, dark and accessibility text sizes, and the iPad form sheet; the old step snapshots removed.
- Report: `docs/reports/2026-12-13-first-launch/` with before and after pictures per screen.

## Steps, in order
| # | Step | Issue | State |
|---|---|---|---|
| 1 | This plan; Alex's yes | forge-ios#196 | done |
| 2 | forge: `welcome.json`, `tour.start.json`, the guides README and component spec, D-49 | forge#112 | done ([forge#113](https://github.com/h3ckman/forge/pull/113)) |
| 3 | forge-ios: the welcome, the sheet per size class, content synced, tests and snapshots | forge-ios#196 | done |
| 4 | Before/after report, logs, PRs in both repos | forge-ios#196, forge#112 | done ([report](../../reports/2026-12-13-first-launch.md)) |

## How we'll know it's done
- A fresh install opens on one screen; Continue lands on Discover with the "Each tab works on its own" tip and no print bar.
- On an iPad simulator the welcome is a form sheet over Discover; in narrow Split View it's full screen.
- Create's first AI suggestion offers Thingforge's model with its size; the Printer tab's empty state sets up a printer; Settings › Help › Show tips turns tips off. None needed the welcome.
- Settings › Help › *Welcome to Thingforge* reopens it.
- Snapshot tests pass at every layout class; the report shows each before and after.
