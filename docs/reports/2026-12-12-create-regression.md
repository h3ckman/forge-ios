# Create after the two goals: what was lost, and what came back

_2026-12-12, simulators (iPhone 18 Pro, iPhone 17e, iPad Pro 11" in portrait; no camera, so the placeholder shows where the camera would be). Issue: [#175](https://github.com/h3ckman/forge-ios/issues/175). Before = b316141 ([#126](https://github.com/h3ckman/forge-ios/pull/126), the describe field fix), now = 7342c48 (after [#162](https://github.com/h3ckman/forge-ios/pull/162)), mockups = round 3 ([`mockups/navigation-rework/`](../mockups/navigation-rework/README.md), Flow 5). How Create works: [`../create.md`](../features/create.md)._

Alex, after the checkpoint build: "The Create screen feels like a real regression. I liked defaulting to a camera view and even the camera view now has way less options."

## iPhone
| Before (#126) | Now (#162) | Round 3 mockup | After this fix |
|---|---|---|---|
| ![before](2026-12-12-create-regression/before-iphone-hybrid.jpg) | ![now opens](2026-12-12-create-regression/now-iphone-opens.jpg) | ![mockup](2026-12-12-create-regression/mockup-part.jpg) | ![after](2026-12-12-create-regression/after-iphone-part.jpg) |
| Opens on the camera. Hybrid: Import · Measure · shutter · Type, the AI chip, Details and Save | **Opens on the typing page** | Part, aiming | Opens on the camera. Part · Scan in the glass capsule; Import · Measure · shutter · Type a number · Questions (fits the iPhone 17e's 375 pt too) |
| ![before modes](2026-12-12-create-regression/before-iphone-modes.jpg) | ![now camera](2026-12-12-create-regression/now-iphone-camera.jpg) | | |
| Five modes in a menu here (the glass segmented capsule where five words fit) | The camera page: Measure · shutter · Type a number; PART · SCAN as words in system blue | | |
| ![before scan](2026-12-12-create-regression/before-iphone-scan.jpg) | ![now scan](2026-12-12-create-regression/now-iphone-scan.jpg) | ![mockup scan](2026-12-12-create-regression/mockup-scan.jpg) | ![after scan](2026-12-12-create-regression/after-iphone-scan.jpg) |
| Scan: Import · Measure · shutter (· Walk around) | Scan: Photos · shutter (· Walk around); no Measure, no Import | Scan, photo mode | Scan: Import · Measure · shutter · Photos (· Walk around) |

Walk around shows only on devices with Object Capture, never in the Simulator.

## iPad and a phone on its side
| Before | Now | Mockup | After |
|---|---|---|---|
| ![before ipad](2026-12-12-create-regression/before-ipad.jpg) | ![now ipad](2026-12-12-create-regression/now-ipad-opens.jpg) | ![mockup ipad](2026-12-12-create-regression/mockup-ipad.jpg) | ![after ipad](2026-12-12-create-regression/after-ipad.jpg) |
| The five modes as a segmented control in a glass capsule | Opens on the typing page; the camera is behind ⋯ › Camera or a link | Camera with the panel as a column | Opens on the camera; Part · Scan in the capsule; every tool |

![Phone on its side, after](2026-12-12-create-regression/after-iphone-landscape.jpg)

On its side, Part · Scan and the tools stand in a column by the shutter, the tools without names (VoiceOver still reads them), as before #162.

## What was there before and is gone or buried now (main, 7342c48)
| What | Before | Now | Planned? | After this fix |
|---|---|---|---|---|
| **The camera first** | Create opened on the camera | The typing page until the camera is used once (D-36) | Yes (round 2 default "to confirm while building") | **Camera first**; Create remembers the page last left, so someone who only types stays on the typing page |
| **Import a model / Test cube** | First tool in the capture bar | Only on the typing page's ＋; none on the camera page | Moved to "the toolbar's ＋", but the camera page has no toolbar | **Import** back as the first tool; hold for New Plate and Test Cube |
| **Measure in Scan** | Scan and Hybrid had Measure (a scan's real size) | Part only | Dropped from Scan's bar | **Measure** for both goals |
| **Questions** (Describe's chat) | In Describe's bar | Panel › Answer a few questions (two taps) | Moved to the panel | **Questions** in Part's bar |
| **Five modes** | Measure · Scan · Describe · Hybrid · Custom | Part · Scan | Yes (D-45 update) | Unchanged: two goals |
| **AI level** | "AI Off" chip over the camera | Panel › AI (Details, then scroll) | Yes ("never a chip over the camera") | Unchanged; ask Alex |
| **Counts in the status row** | Photo count, LiDAR distance, "3 of 8 sides" | One hint at a time; distance only inside "Move closer · 62 cm"; Scan's photo line | Yes (round 1 review, item 8) | Unchanged |
| **Settings** | Gear in Create's navigation bar | No gear on the camera page (the page hides the bar) | Not discussed | Unchanged; still rough |
| **Details** | Toolbar button | The button at the end of the describe field | Yes | Unchanged |
| Full screen, *Type*, *Undo* while measuring | — | New in #162 | Yes | Kept |

## The Part · Scan switcher
Alex, during this fix: "I liked how the mode-switcher on the camera view looked before the UI nav overhaul - it was reminiscent of Apple's camera app and felt native." Before #162 it was a system segmented control in a glass capsule (the iPad picture above; iPhones too narrow for five words got a menu). Round 3 drew plain words instead, and the build followed it: *PART  SCAN* in capitals, the chosen one in system blue (the app's tint, not the mockups' ember), both words fixed in place, swiping only across the camera. Alex chose the capsule: the fix brings back the segmented control in its glass capsule, now with two goals, so it fits every width; swiping across the camera still switches. On a phone on its side it sits at the top of the tool column.

## Still rough (not in this fix)
- No camera picture in these screenshots: the Simulator has none, so the live camera, the depth mesh and the box from round 3 aren't shown (they are E-AR's work, [`plans/create-camera.md`](../plans/create-camera.md)).
- The AI level and Settings aren't on the camera page; Alex to say whether he wants them there.
- Opening Create on the camera asks for camera access on the first visit to the tab (D-36 asked to wait until the camera was chosen; Alex chose the camera first).
- With five tools, "Type a number" shrinks a little on the iPhone 17e.
